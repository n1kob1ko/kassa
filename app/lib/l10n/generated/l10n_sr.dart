// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'l10n.dart';

// ignore_for_file: type=lint

/// The translations for Serbian (`sr`).
class L10nSr extends L10n {
  L10nSr([String locale = 'sr']) : super(locale);

  @override
  String get languageSectionTitle => 'Jezik';

  @override
  String get languageSheetTitle => 'Jezik';

  @override
  String get languageChangeLabel => 'Promeni jezik';

  @override
  String get loginTitle => 'Unesi PIN';

  @override
  String get loginHint => 'Svako ima svoj PIN';

  @override
  String get loginWrongPin => 'Kasa ne poznaje ovaj PIN.';

  @override
  String get loginFailed => 'Nije uspelo. Pokušaj ponovo.';

  @override
  String loginDigitsEntered(int filled) {
    return 'Uneto cifara: $filled od 4';
  }

  @override
  String get shellTabKassa => 'Kasa';

  @override
  String get shellTabBons => 'Računi';

  @override
  String get shellTabOverview => 'Pregled';

  @override
  String get shellTabItems => 'Artikli';

  @override
  String get shellTabClose => 'Zaključak';

  @override
  String get shellOffline => 'Nema interneta. Naplata gotovinom i dalje radi.';

  @override
  String shellSwitchStaff(String name) {
    return 'Promeni zaposlenog, trenutno: $name';
  }

  @override
  String get shellSettings => 'Podešavanja';

  @override
  String get uiUndo => 'Poništi';

  @override
  String get uiKeypadComma => 'Zarez';

  @override
  String get uiKeypadDot => 'Tačka';

  @override
  String get uiKeypadDelete => 'Obriši poslednju cifru';

  @override
  String get uiReceiptQr => 'QR kod računa';

  @override
  String get uiListSeparator => ', ';

  @override
  String kassaItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count artikala',
      few: '$count artikla',
      one: '$count artikal',
    );
    return '$_temp0';
  }

  @override
  String kassaCategoryLabel(String name, String items) {
    return '$name, $items';
  }

  @override
  String get kassaFavorites => 'Omiljeno';

  @override
  String get kassaWithImages => 'Sa slikama';

  @override
  String get kassaCompact => 'Kompaktno';

  @override
  String get kassaPlusDeposit => '+ kaucija';

  @override
  String get kassaNotForSale => 'Nije u prodaji';

  @override
  String kassaOnReceipt(int count) {
    return '$count na računu';
  }

  @override
  String get kassaTagVegan => 'VEGAN';

  @override
  String get kassaTagSpicy => 'LJUTO';

  @override
  String kassaOneLess(String name) {
    return 'Jedan manje: $name';
  }

  @override
  String kassaOneMore(String name) {
    return 'Jedan više: $name';
  }

  @override
  String get kassaReceipt => 'Račun';

  @override
  String get kassaClearCart => 'Isprazni račun';

  @override
  String get kassaCartCleared => 'Račun ispražnjen';

  @override
  String get kassaEmptyTitle => 'Još ništa nije otkucano';

  @override
  String get kassaEmptyHint =>
      'Dodirni artikal. Svaki dodir ga jednom dodaje na račun.';

  @override
  String get kassaTotal => 'Ukupno';

  @override
  String kassaDepositIncluded(String amount) {
    return 'od toga kaucija $amount';
  }

  @override
  String kassaTaxIncluded(String amount) {
    return 'uklj. PDV $amount';
  }

  @override
  String get kassaCash => 'Gotovina';

  @override
  String get kassaCard => 'Kartica';

  @override
  String get kassaCardNotSetUp => 'nije podešena';

  @override
  String get kassaCardLoggedOut => 'nema prijave';

  @override
  String get kassaCardNoInternet => 'nema interneta';

  @override
  String kassaCardFrom(String amount) {
    return 'od $amount';
  }

  @override
  String get kassaCancel => 'Otkaži';

  @override
  String get kassaAddToReceipt => 'Dodaj na račun';

  @override
  String kassaStillToChoose(String groups) {
    return 'Još izaberi: $groups';
  }

  @override
  String get kassaPickOne => 'izaberi jedno';

  @override
  String get kassaAtMostOne => 'najviše jedno';

  @override
  String kassaAtLeast(int min) {
    return 'najmanje $min';
  }

  @override
  String kassaUpTo(int max) {
    return 'do $max';
  }

  @override
  String get kassaPleaseChoose => 'Izaberi';

  @override
  String kassaChosenCount(int count) {
    return 'Izabrano: $count';
  }

  @override
  String kassaOptionChosen(String name) {
    return '$name, izabrano';
  }

  @override
  String get kassaPayCashTitle => 'Plaćanje gotovinom';

  @override
  String get kassaBackToReceipt => 'Nazad na račun';

  @override
  String get kassaAmountDue => 'Za plaćanje';

  @override
  String get kassaGiven => 'Primljeno';

  @override
  String get kassaExact => 'Tačno';

  @override
  String get kassaOtherAmount => 'Drugi iznos';

  @override
  String get kassaShowSuggestions => 'Prikaži predloge';

  @override
  String get kassaStillMissing => 'Nedostaje';

  @override
  String get kassaChange => 'Kusur';

  @override
  String get kassaSaveFailed =>
      'Račun nije mogao da se sačuva. Pokušaj ponovo.';

  @override
  String get kassaFinish => 'Završi';

  @override
  String get kassaFinishAndPrint => 'Završi i štampaj račun';

  @override
  String get kassaWaitingForCard => 'Čeka se kartica';

  @override
  String get kassaCardHint => 'Kupac prislanja karticu ili telefon na uređaj.';

  @override
  String get kassaPaid => 'Plaćeno';

  @override
  String kassaReceiptNumber(int number) {
    return 'Račun br. $number';
  }

  @override
  String get kassaPaidExact => 'Tačan iznos';

  @override
  String get kassaGiveChange => 'Vrati kusur';

  @override
  String get kassaGiveChangeFromDrawer => 'Vrati kusur iz fioke';

  @override
  String get kassaPaidByCard => 'Plaćeno karticom';

  @override
  String get kassaNextCustomer => 'Sledeći kupac';

  @override
  String get kassaPrinting => 'Račun se štampa …';

  @override
  String get kassaPrinted => 'Račun odštampan';

  @override
  String get kassaPrintAgain => 'Štampaj ponovo';

  @override
  String get cardAlreadyRunning => 'Plaćanje karticom je već u toku.';

  @override
  String get cardEmptyReceipt => 'Račun je prazan.';

  @override
  String cardMinimum(String amount) {
    return 'Plaćanje karticom tek od $amount.';
  }

  @override
  String get cardNotStarted => 'Plaćanje karticom nije moglo da se pokrene.';

  @override
  String get cardDeclined => 'Plaćanje karticom nije završeno.';

  @override
  String get cardCancelled => 'Plaćanje karticom je otkazano.';

  @override
  String get cardNoInternet =>
      'Nema interneta. Plaćanje karticom trenutno ne radi.';

  @override
  String get cardNotLoggedIn =>
      'SumUp nije prijavljen. Prijavi se u podešavanjima.';

  @override
  String get cardNoReader =>
      'Čitač kartica nije povezan. Poveži ga u podešavanjima.';

  @override
  String get cardPermission => 'Kassa treba dozvolu za Bluetooth i lokaciju.';

  @override
  String get cardFailed => 'Plaćanje karticom nije uspelo.';

  @override
  String cardFailedDetail(String detail) {
    return 'Plaćanje karticom nije uspelo. ($detail)';
  }

  @override
  String get printNotSetUp => 'Štampač za račune nije podešen.';

  @override
  String get printUnreachable =>
      'Štampač nije spreman. Da li je uključen i povezan?';

  @override
  String get printNoPermission =>
      'Kassa nema dozvolu da koristi štampač. Odobri je.';

  @override
  String get printPaperOut => 'Štampač nije spreman. Nema papira.';

  @override
  String get printCoverOpen => 'Štampač nije spreman. Poklopac je otvoren.';

  @override
  String get printTimeout => 'Štampač nije spreman. Ne odgovara.';

  @override
  String outageTitle(String since) {
    return 'Potpis ne radi od $since';
  }

  @override
  String get outageSellOn => 'Možeš normalno da nastaviš sa prodajom.';

  @override
  String get outageKeepsWorking => 'Kasa i dalje radi. Javi šefu.';

  @override
  String get outageRejected =>
      'A-Trust je odbio pristupne podatke. Pozovi šefa.';

  @override
  String get outageNotYet => 'Još ne radi.';

  @override
  String get outageBack => 'Potpis ponovo radi.';

  @override
  String get outageRetry => 'Proveri ponovo';

  @override
  String get outageRepin => 'Ponovo unesi PIN';

  @override
  String get unclearTitle => 'Da li je ovo plaćanje karticom uspelo?';

  @override
  String unclearStarted(String time, String name) {
    return 'Pokrenuto u $time ($name)';
  }

  @override
  String unclearMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'i još $count',
    );
    return '$_temp0';
  }

  @override
  String unclearNoAnswer(String amount, String time) {
    return 'Kasa nije dobila odgovor od SumUp-a. U aplikaciji SumUp, pod „Prodaja“, proveri da li je uplata od $amount stigla u $time.';
  }

  @override
  String get unclearUnreadable =>
      'Račun više ne može da se sastavi jer se jelovnik promenio. Izaberi Ne. Ako je novac stigao na SumUp, vrati ga u aplikaciji SumUp i naplati ponovo.';

  @override
  String get unclearFailed => 'Nije uspelo. Pokušaj ponovo.';

  @override
  String get unclearYes => 'Da, stiglo je';

  @override
  String get unclearNo => 'Ne, nije stiglo';

  @override
  String get unclearEffectPaidPrint =>
      'Kasa beleži račun kao plaćanje karticom i štampa ga.';

  @override
  String get unclearEffectPaid => 'Kasa beleži račun kao plaćanje karticom.';

  @override
  String get unclearEffectRestore =>
      'Kasa odbacuje plaćanje i vraća artikle na račun.';

  @override
  String get unclearEffectDiscard =>
      'Kasa odbacuje plaćanje. Trenutni račun na kasi ostaje kakav jeste.';

  @override
  String get unclearConfirm => 'Potvrdi';

  @override
  String get unclearBack => 'Nazad';

  @override
  String get dateMonthJanuary => 'januar';

  @override
  String get dateMonthFebruary => 'februar';

  @override
  String get dateMonthMarch => 'mart';

  @override
  String get dateMonthApril => 'april';

  @override
  String get dateMonthMay => 'maj';

  @override
  String get dateMonthJune => 'jun';

  @override
  String get dateMonthJuly => 'jul';

  @override
  String get dateMonthAugust => 'avgust';

  @override
  String get dateMonthSeptember => 'septembar';

  @override
  String get dateMonthOctober => 'oktobar';

  @override
  String get dateMonthNovember => 'novembar';

  @override
  String get dateMonthDecember => 'decembar';

  @override
  String get dateWeekdayMonday => 'ponedeljak';

  @override
  String get dateWeekdayTuesday => 'utorak';

  @override
  String get dateWeekdayWednesday => 'sreda';

  @override
  String get dateWeekdayThursday => 'četvrtak';

  @override
  String get dateWeekdayFriday => 'petak';

  @override
  String get dateWeekdaySaturday => 'subota';

  @override
  String get dateWeekdaySunday => 'nedelja';

  @override
  String get dateWeekdayShortMonday => 'pon';

  @override
  String get dateWeekdayShortTuesday => 'uto';

  @override
  String get dateWeekdayShortWednesday => 'sre';

  @override
  String get dateWeekdayShortThursday => 'čet';

  @override
  String get dateWeekdayShortFriday => 'pet';

  @override
  String get dateWeekdayShortSaturday => 'sub';

  @override
  String get dateWeekdayShortSunday => 'ned';

  @override
  String dateWeekdayDayMonth(String weekday, int day, String month) {
    return '$weekday, $day. $month';
  }

  @override
  String get bonsTitle => 'Računi';

  @override
  String bonsToday(String day) {
    return 'Danas, $day';
  }

  @override
  String bonsDayLabel(String weekday, int day, String month) {
    return '$weekday, $day. $month';
  }

  @override
  String get bonsChooseDay => 'Izaberi dan';

  @override
  String get bonsNoneThatDay => 'Tog dana nema računa.';

  @override
  String get bonsNoneToday => 'Danas još nema računa.';

  @override
  String get bonsNoneForFilter => 'Nema računa za ovaj filter.';

  @override
  String get bonsFilterAll => 'Svi';

  @override
  String get bonsCash => 'Gotovina';

  @override
  String get bonsCard => 'Kartica';

  @override
  String get bonsCashAndCard => 'Gotovina + kartica';

  @override
  String get bonsVoided => 'Stornirano';

  @override
  String get bonsVoidReceipt => 'Storno';

  @override
  String get bonsKindStart => 'Početni račun';

  @override
  String get bonsKindMonth => 'Mesečni račun';

  @override
  String get bonsKindYear => 'Godišnji račun';

  @override
  String get bonsKindZero => 'Nulti račun';

  @override
  String get bonsKindCollective => 'Zbirni račun';

  @override
  String get bonsKindClosing => 'Završni račun';

  @override
  String bonsNumberShort(int number) {
    return 'Br. $number';
  }

  @override
  String get bonsPrint => 'Štampaj';

  @override
  String get bonsVoid => 'Storniraj';

  @override
  String get bonsNothingSelected => 'Dodirni račun da ga otvoriš.';

  @override
  String bonsTime(String time) {
    return '$time';
  }

  @override
  String get bonsDeposit => 'Kaucija';

  @override
  String bonsTaxRate(int percent) {
    return 'PDV $percent %';
  }

  @override
  String get bonsPayment => 'Plaćanje';

  @override
  String bonsVoidOf(String number) {
    return 'Storno računa br. $number';
  }

  @override
  String bonsVoidedBy(String name) {
    return 'Stornirano: $name';
  }

  @override
  String bonsCreatedBy(String name) {
    return 'Kreirano: $name';
  }

  @override
  String bonsRungUpBy(String name) {
    return 'Kasir: $name';
  }

  @override
  String get bonsVoidedNotCounted =>
      'Stornirano. Ovaj račun se ne računa u promet.';

  @override
  String bonsVoidedByNotCounted(String name) {
    return 'Stornirano: $name. Ovaj račun se ne računa u promet.';
  }

  @override
  String bonsCashBoxId(String id) {
    return 'ID kase $id';
  }

  @override
  String get bonsTestReceipt => 'Probni račun';

  @override
  String get bonsDeviceFailed => 'Sigurnosni uređaj ne radi';

  @override
  String get bonsOutageTitle => 'Otkaz sigurnosnog uređaja';

  @override
  String bonsOutageStart(String number, String time) {
    return 'Početak: račun br. $number, $time';
  }

  @override
  String bonsOutageEnd(String number, String time) {
    return 'Kraj: račun br. $number, $time';
  }

  @override
  String bonsOutageCount(String count) {
    return 'Računi bez potpisa: $count';
  }

  @override
  String get bonsProbeSignature => 'Probni račun sa probnim potpisom.';

  @override
  String get bonsQrOnPaper => 'QR kod je i na odštampanom računu.';

  @override
  String get bonsVoidFailed =>
      'Storno nije mogao da se sačuva. Pokušaj ponovo.';

  @override
  String get bonsVoidOlderThanProbe =>
      'Ovaj račun je stariji od probnog potpisa i ne može da se stornira.';

  @override
  String get bonsVoidFromTestTime =>
      'Ovaj račun je iz probnog perioda i ne može da se stornira.';

  @override
  String bonsVoidQuestion(int number) {
    return 'Stornirati račun br. $number?';
  }

  @override
  String bonsVoidCashBack(String amount) {
    return 'Vraćaš $amount u gotovini.';
  }

  @override
  String get bonsVoidCardHint =>
      'Novac se ne vraća sam od sebe. Uradi povraćaj u aplikaciji SumUp.';

  @override
  String get bonsVoidConfirmCard => 'Storniraj, vraćam u SumUp-u';

  @override
  String get bonsVoidConfirm => 'Da, storniraj';

  @override
  String get itemsTitle => 'Artikli';

  @override
  String get itemsWithChoice => 'Sa izborom';

  @override
  String itemsPlusDeposit(String amount) {
    return 'plus kaucija $amount';
  }

  @override
  String get itemsColumnItem => 'Artikal';

  @override
  String get itemsPrice => 'Cena';

  @override
  String get itemsFavorite => 'Omiljeno';

  @override
  String get itemsInSale => 'U prodaji';

  @override
  String itemsFavoriteRemove(String name) {
    return 'Ukloni $name iz omiljenih';
  }

  @override
  String itemsFavoriteAdd(String name) {
    return 'Dodaj $name u omiljene';
  }

  @override
  String itemsInSaleLabel(String name) {
    return '$name u prodaji';
  }

  @override
  String get itemsChangePrice => 'Promeni cenu';

  @override
  String itemsDepositToggle(String amount) {
    return 'Kaucija $amount';
  }

  @override
  String get itemsVegan => 'Vegansko';

  @override
  String get itemsSpicy => 'Ljuto';

  @override
  String get itemsTaxRate => 'Stopa PDV-a';

  @override
  String get itemsChoiceWhenRinging => 'Izbor pri kucanju';

  @override
  String itemsChoiceGroups(String groups) {
    return '$groups.';
  }

  @override
  String get itemsWriteFailed => 'Nije uspelo. Pokušaj ponovo.';

  @override
  String itemsNewPrice(String amount) {
    return 'Nova cena, trenutno $amount';
  }

  @override
  String get itemsApply => 'Primeni';

  @override
  String get itemsNewItem => 'Novi artikal';

  @override
  String get itemsNewCategory => 'Kategorija';

  @override
  String get itemsEditCategory => 'Uredi kategoriju';

  @override
  String get itemsName => 'Naziv';

  @override
  String get itemsSave => 'Sačuvaj';

  @override
  String get itemsCreate => 'Dodaj';

  @override
  String get itemsNext => 'Dalje';

  @override
  String get itemsChangeName => 'Promeni naziv';

  @override
  String get itemsCategory => 'Kategorija';

  @override
  String get itemsRemove => 'Ukloni artikal';

  @override
  String itemsRemoved(String name) {
    return '$name je uklonjen';
  }

  @override
  String itemsRemovedList(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Uklonjeni artikli ($count)',
      few: 'Uklonjena artikla ($count)',
      one: 'Uklonjen artikal ($count)',
    );
    return '$_temp0';
  }

  @override
  String get itemsRestore => 'Vrati';

  @override
  String get itemsMoveTitle => 'U koju kategoriju?';

  @override
  String get categorySheetNewTitle => 'Nova kategorija';

  @override
  String get categorySheetEditTitle => 'Uredi kategoriju';

  @override
  String get categoryTicketTo => 'Bon ide u';

  @override
  String get categoryTicketToHint =>
      'Važi za ovu kasu. Može se promeniti i u podešavanjima pod Kuhinja.';

  @override
  String get categoryRemove => 'Ukloni kategoriju';

  @override
  String categoryRemoveBlocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'U njoj je još $count artikala. Ukloniti se može tek kad je kategorija prazna.',
      few:
          'U njoj su još $count artikla. Ukloniti se može tek kad je kategorija prazna.',
      one:
          'U njoj je još $count artikal. Ukloniti se može tek kad je kategorija prazna.',
    );
    return '$_temp0';
  }

  @override
  String categoryRemoved(String name) {
    return '$name je uklonjena';
  }

  @override
  String get overviewTitle => 'Pregled';

  @override
  String get overviewRangeToday => 'Danas';

  @override
  String get overviewRange7 => '7 dana';

  @override
  String get overviewRange30 => '30 dana';

  @override
  String get overviewLast7 => 'Poslednjih 7 dana';

  @override
  String get overviewLast30 => 'Poslednjih 30 dana';

  @override
  String overviewHourRange(int from, int to) {
    return '$from–$to h';
  }

  @override
  String overviewSameAsWeekday(String weekday) {
    return 'Isto kao $weekday prošle sedmice';
  }

  @override
  String overviewMoreThanWeekday(int percent, String weekday) {
    return '$percent % više nego $weekday prošle sedmice';
  }

  @override
  String overviewLessThanWeekday(int percent, String weekday) {
    return '$percent % manje nego $weekday prošle sedmice';
  }

  @override
  String overviewSameAsDaysBefore(int days) {
    return 'Isto kao prethodnih $days dana';
  }

  @override
  String overviewMoreThanDaysBefore(int percent, int days) {
    return '$percent % više nego prethodnih $days dana';
  }

  @override
  String overviewLessThanDaysBefore(int percent, int days) {
    return '$percent % manje nego prethodnih $days dana';
  }

  @override
  String get overviewRevenue => 'Promet';

  @override
  String get overviewReceipts => 'Računi';

  @override
  String get overviewPerReceipt => 'Po računu';

  @override
  String get overviewVoids => 'Storna';

  @override
  String get overviewPerHour => 'Promet po satu';

  @override
  String get overviewPerDay => 'Promet po danu';

  @override
  String get overviewNoneInRange => 'Još nema računa u ovom periodu.';

  @override
  String overviewBarLabel(String label, String amount) {
    return '$label, $amount';
  }

  @override
  String get overviewLoadFailed => 'Brojke nisu mogle da se učitaju.';

  @override
  String get overviewRetry => 'Pokušaj ponovo';

  @override
  String get overviewPayments => 'Načini plaćanja';

  @override
  String get overviewNoReceipts => 'Još nema računa.';

  @override
  String get overviewTopItems => 'Najprodavanije';

  @override
  String get overviewByCategory => 'Po kategoriji';

  @override
  String closeClockTime(String time) {
    return '$time';
  }

  @override
  String closeBonCount(int count, String formatted) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$formatted računa',
      few: '$formatted računa',
      one: '$formatted račun',
    );
    return '$_temp0';
  }

  @override
  String get closeReasonBank => 'Banka';

  @override
  String get closeReasonPurchase => 'Nabavka';

  @override
  String get closeReasonChange => 'Sitniš';

  @override
  String get closeReasonOther => 'Ostalo';

  @override
  String get closeCashIn => 'Polog gotovine';

  @override
  String get closeCashOut => 'Podizanje gotovine';

  @override
  String get closeCloseSheet => 'Zatvori';

  @override
  String get closeAmount => 'Iznos';

  @override
  String get closeReason => 'Razlog';

  @override
  String get closeSaveCashIn => 'Sačuvaj polog';

  @override
  String get closeSaveCashOut => 'Sačuvaj podizanje';

  @override
  String get closeFloatTitle => 'Sitniš';

  @override
  String get closeFloatQuestionDrawer =>
      'Koliko sitniša je ujutru bilo u fioci?';

  @override
  String get closeFloatQuestion => 'Koliko sitniša je ujutru bilo?';

  @override
  String get closeSaveFloat => 'Sačuvaj sitniš';

  @override
  String get closeNothingTyped => 'Još ništa nije uneto';

  @override
  String get closeExact => 'Slaže se';

  @override
  String get closeMissing => 'Nedostaje';

  @override
  String get closeTooMuchDrawer => 'Višak u fioci';

  @override
  String get closeTooMuchCash => 'Višak gotovine';

  @override
  String get closeCountDrawer => 'Prebroj novac u fioci';

  @override
  String get closeCountCash => 'Prebroj gotovinu';

  @override
  String closeStep(int step, int total) {
    return 'Korak $step od $total';
  }

  @override
  String get closeExpectedDrawer => 'Očekivano u fioci';

  @override
  String get closeExpectedCash => 'Očekivano u gotovini';

  @override
  String get closeCounted => 'Prebrojano';

  @override
  String get closeNext => 'Dalje';

  @override
  String get closeLeaveInDrawer => 'Ostavi u fioci';

  @override
  String get closeFloatForTomorrow => 'Sitniš za sutra';

  @override
  String get closeDifferenceToExpected => 'Razlika od očekivanog';

  @override
  String get closeLeaveQuestionDrawer => 'Koliko ostaje u fioci kao sitniš?';

  @override
  String get closeLeaveQuestion => 'Koliko ostaje kao sitniš?';

  @override
  String get closeMoreThanCounted =>
      'U fioci ne može da ostane više nego što je prebrojano.';

  @override
  String get closeYouTakeOut => 'Uzimaš';

  @override
  String get closeBack => 'Nazad';

  @override
  String get closeCloseDay => 'Zaključi dan';

  @override
  String get closeDayClosed => 'Dan zaključen';

  @override
  String get closeDayIsClosed => 'Dan je zaključen.';

  @override
  String get closeNoOpenDay => 'Nema otvorenog dana.';

  @override
  String get closeNextDayStarts => 'Sledeći dan počinje prvim računom.';

  @override
  String closeTakenOut(String amount) {
    return 'Uzeto: $amount';
  }

  @override
  String closeTomorrowDrawer(String amount) {
    return 'Za sutra u fioci ostaje $amount sitniša.';
  }

  @override
  String closeTomorrow(String amount) {
    return 'Za sutra ostaje $amount sitniša.';
  }

  @override
  String closeClosedBy(String name, String time) {
    return 'Zaključeno: $name, $time';
  }

  @override
  String get closePrintReport => 'Štampaj izveštaj';

  @override
  String get closeToKassa => 'Na kasu';

  @override
  String get closeReportPrinted => 'Izveštaj odštampan.';

  @override
  String get closeTitle => 'Dnevni zaključak';

  @override
  String get closeDay => 'Dan';

  @override
  String get closeMonth => 'Mesec';

  @override
  String get closePastDays => 'Prethodni dani';

  @override
  String get closePastDaysNone => 'Još nema zaključenih dana.';

  @override
  String get closePastDaysMore => 'Prikaži starije dane';

  @override
  String get closeClosedPill => 'Zaključeno';

  @override
  String get closeLoadFailed => 'Nije uspelo. Ponovo otvori ovaj deo.';

  @override
  String get closeDrawer => 'Fioka za novac';

  @override
  String get closeCash => 'Gotovina';

  @override
  String get closeFloatMorning => 'Sitniš ujutru';

  @override
  String get closeStillOpen => 'Još otvoreno';

  @override
  String get closeCashTakings => 'Prihod u gotovini';

  @override
  String closeDeposited(String reason) {
    return 'Polog: $reason';
  }

  @override
  String closeWithdrawn(String reason) {
    return 'Podizanje: $reason';
  }

  @override
  String get closeDifference => 'Razlika';

  @override
  String get closeIncome => 'Prihodi';

  @override
  String get closeTotal => 'Ukupno';

  @override
  String get closeTax => 'Porez';

  @override
  String get closeRevenue => 'Promet';

  @override
  String get closeOfWhichVat => 'od toga PDV';

  @override
  String closeVatRate(int percent) {
    return 'PDV $percent %';
  }

  @override
  String get closeDepositNoVat => 'Kaucija, bez PDV-a';

  @override
  String get closeForgotten => 'Poslednji dan još nije zaključen.';

  @override
  String get closeNow => 'Zaključi sada';

  @override
  String get dateMonthShortJanuary => 'jan';

  @override
  String get dateMonthShortFebruary => 'feb';

  @override
  String get dateMonthShortMarch => 'mar';

  @override
  String get dateMonthShortApril => 'apr';

  @override
  String get dateMonthShortMay => 'maj';

  @override
  String get dateMonthShortJune => 'jun';

  @override
  String get dateMonthShortJuly => 'jul';

  @override
  String get dateMonthShortAugust => 'avg';

  @override
  String get dateMonthShortSeptember => 'sep';

  @override
  String get dateMonthShortOctober => 'okt';

  @override
  String get dateMonthShortNovember => 'nov';

  @override
  String get dateMonthShortDecember => 'dec';

  @override
  String closeMonthYear(String month, int year) {
    return '$month $year';
  }

  @override
  String closePeriodSameYear(String from, String to, int year) {
    return '$from – $to $year';
  }

  @override
  String closePeriodTwoYears(String from, String to) {
    return '$from – $to';
  }

  @override
  String closePeriodDates(String from, String to) {
    return '$from – $to';
  }

  @override
  String get closeMonthlyReport => 'Mesečni obračun';

  @override
  String get closeReport => 'Obračun';

  @override
  String get closePeriod => 'Period';

  @override
  String closeFirstMonthlyReport(String date) {
    return 'Prvi mesečni obračun biće dostupan: $date.';
  }

  @override
  String closeDayMonth(int day, String month) {
    return '$day. $month';
  }

  @override
  String get closeNoReceiptsInPeriod => 'U ovom periodu nema računa.';

  @override
  String get closeRangeHint => 'Dodirni prvi mesec, pa poslednji.';

  @override
  String closeMonthAvailableHint(String month, String date) {
    return 'Obračun za $month biće dostupan kad se mesec završi ($date).';
  }

  @override
  String get closeTestMode => 'Probni rad';

  @override
  String get closePeriodPrinted => 'Obračun odštampan.';

  @override
  String get closeSignatureYear => 'Godišnji račun potpisa';

  @override
  String get closeSignatureMonth => 'Mesečni račun potpisa';

  @override
  String get closeSignatureComes => 'Dolazi automatski sa sledećim računom.';

  @override
  String closeSignatureCreated(String date, String time, int number) {
    return 'Kreirano $date u $time, račun br. $number';
  }

  @override
  String get closePrint => 'Štampaj';

  @override
  String get closeDays => 'Dani';

  @override
  String get closeMonths => 'Meseci';

  @override
  String get closeScreenOnly => 'samo na ekranu, ne na papiru';

  @override
  String get closeAlsoOnPaper => 'i na papiru';

  @override
  String get closeOneMonth => 'Jedan mesec';

  @override
  String get closeFromTo => 'Od – do';

  @override
  String get closeYearBefore => 'Prethodna godina';

  @override
  String get closeYearAfter => 'Sledeća godina';

  @override
  String get closeNoPrinter => 'Štampač nije podešen.';

  @override
  String get settingsTitle => 'Podešavanja';

  @override
  String settingsRegisterAt(String business) {
    return 'Kassa 1 – $business';
  }

  @override
  String get settingsDevices => 'Uređaji na ovoj kasi';

  @override
  String get settingsDrawer => 'Fioka za novac';

  @override
  String get settingsDrawerHelp => 'Isključi ako nema fioke za novac.';

  @override
  String get settingsDeviceTest => 'Testiraj uređaje';

  @override
  String get settingsDeviceTestHelp => 'Probna štampa, otvaranje fioke.';

  @override
  String get settingsDisplay => 'Prikaz';

  @override
  String get settingsImages => 'Artikli sa slikama';

  @override
  String get settingsImagesHelp => 'Veliki tasteri sa fotografijom.';

  @override
  String get settingsView => 'Izgled';

  @override
  String get settingsViewHelp =>
      'Tamni izgled je prijatniji uveče i u tamnim prostorijama.';

  @override
  String get settingsThemeSystem => 'Kao tablet';

  @override
  String get settingsThemeLight => 'Svetlo';

  @override
  String get settingsThemeDark => 'Tamno';

  @override
  String get settingsRegister => 'Kasa';

  @override
  String get settingsVoidChef => 'Storno samo šef';

  @override
  String get settingsVoidChefHelp =>
      'Tada zaposleni ne mogu da storniraju račune.';

  @override
  String get settingsPayments => 'Plaćanje';

  @override
  String get settingsSplitPayment => 'Deo gotovinom, ostatak karticom';

  @override
  String get settingsCardTip => 'Bakšiš pri plaćanju karticom';

  @override
  String get settingsDiscount => 'Popust';

  @override
  String get settingsOpenAmount => 'Slobodan iznos';

  @override
  String get settingsAccessOff => 'Niko';

  @override
  String get settingsAccessAll => 'Svi';

  @override
  String get settingsAccessChef => 'Samo šef';

  @override
  String get settingsKind => 'Vrsta kase';

  @override
  String get settingsKindImbiss => 'Brza hrana';

  @override
  String get settingsKindImbissHelp => 'Otkucaj i odmah naplati';

  @override
  String get settingsKindRestaurant => 'Restoran';

  @override
  String get settingsKindRestaurantHelp => 'Stolovi i otvorene porudžbine';

  @override
  String settingsKindBlocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count porudžbina je otvoreno. Prvo ih naplati ili storniraj.',
      few: '$count porudžbine su otvorene. Prvo ih naplati ili storniraj.',
      one: '$count porudžbina je otvorena. Prvo je naplati ili storniraj.',
    );
    return '$_temp0';
  }

  @override
  String get settingsKindPlanLocked =>
      'Restoran je poseban paket. Pitaj svog dobavljača.';

  @override
  String settingsKindPlanPending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Tvoj paket je Brza hrana. Kasa prelazi na Brzu hranu čim $count otvorenih porudžbina bude naplaćeno ili stornirano.',
      few:
          'Tvoj paket je Brza hrana. Kasa prelazi na Brzu hranu čim $count otvorene porudžbine budu naplaćene ili stornirane.',
      one:
          'Tvoj paket je Brza hrana. Kasa prelazi na Brzu hranu čim $count otvorena porudžbina bude naplaćena ili stornirana.',
    );
    return '$_temp0';
  }

  @override
  String get settingsKindPlanRestaurant =>
      'Tvoj paket je Restoran. Pojedinačnu kasu možeš da prebaciš na Brzu hranu, na primer na pultu za preuzimanje.';

  @override
  String get settingsTables => 'Stolovi';

  @override
  String get settingsTableCount => 'Broj stolova';

  @override
  String get settingsOrderCancel => 'Storno poručenog';

  @override
  String get settingsDepositReturn => 'Povrat kaucije';

  @override
  String get settingsVoucher => 'Vaučer';

  @override
  String get settingsVoucherInfo => 'Prodaj i iskoristi vaučere';

  @override
  String get settingsInvoice => 'Faktura za firmu';

  @override
  String get settingsInvoiceInfo => 'Štampaj račun sa imenom i adresom kupca';

  @override
  String get settingsReceiptTitle => 'Račun za kupca';

  @override
  String get settingsReceiptAlways => 'Uvek štampaj';

  @override
  String get settingsReceiptAlwaysInfo => 'Posle svake prodaje, kao do sada';

  @override
  String get settingsReceiptBoth => 'Štampano i digitalno';

  @override
  String get settingsReceiptBothInfo => 'Štampaj i dodatno prikaži QR kod';

  @override
  String get settingsReceiptDigital => 'Digitalno, štampa na zahtev';

  @override
  String get settingsReceiptDigitalInfo =>
      'Prikaži QR kod, štampaj samo na dodir';

  @override
  String get settingsReceiptNeedsServer =>
      'Radi samo kad je kasa povezana sa serverom.';

  @override
  String get settingsReceiptQrHint => 'Kupac mora da vidi QR kod na ekranu.';

  @override
  String settingsVersion(String version) {
    return 'Kassa verzija $version';
  }

  @override
  String get kitchenTitle => 'KUHINJA';

  @override
  String get kitchenVoided => 'STORNO';

  @override
  String get kitchenCopy => 'KOPIJA';

  @override
  String get kitchenSample => 'PROBA';

  @override
  String kitchenTable(int number) {
    return 'Sto $number';
  }

  @override
  String kitchenCounter(int number) {
    return 'Pult $number';
  }

  @override
  String kitchenMovedTo(String from, String to) {
    return '$from je sada $to';
  }

  @override
  String get settingsKitchen => 'Kuhinja';

  @override
  String get settingsKitchenMode => 'Kuhinjski bon';

  @override
  String get settingsKitchenOff => 'Isključeno';

  @override
  String get settingsKitchenAtReceiptPrinter => 'Na štampaču računa';

  @override
  String get settingsKitchenAtKitchenPrinter => 'Na kuhinjskom štampaču';

  @override
  String get settingsKitchenLanguage => 'Jezik kuhinjskog bona';

  @override
  String get settingsKitchenNoPrinter =>
      'Kuhinjski štampač nije podešen. Kuhinjski bon se neće štampati.';

  @override
  String get settingsKitchenCategories => 'Kategorije za kuhinju';

  @override
  String get settingsKitchenCategoryOn => 'idu na kuhinjski bon';

  @override
  String get settingsKitchenCategoryOff => 'ne idu na kuhinjski bon';

  @override
  String get settingsKitchenPreview => 'Pregled';

  @override
  String get settingsKitchenSample => 'Štampaj probu';

  @override
  String get settingsKitchenSamplePrinting => 'Štampa se …';

  @override
  String get settingsKitchenSamplePrinted => 'Proba odštampana.';

  @override
  String get kassaKitchenNotPrinted => 'Kuhinjski bon nije odštampan';

  @override
  String get kassaKitchenPrint => 'Štampaj kuhinjski bon';

  @override
  String get kassaKitchenPrinting => 'Kuhinjski bon se štampa …';

  @override
  String get kassaKitchenPrinted => 'Kuhinjski bon odštampan.';

  @override
  String get bonsKitchenNothing => 'Na ovom računu nema ničega za kuhinju.';

  @override
  String get settingsKitchenNoReceiptPrinter =>
      'Štampač računa nije podešen. Kuhinjski bon se neće štampati.';

  @override
  String kassaKitchenLateMore(int count) {
    return 'Još neodštampanih kuhinjskih bonova: $count';
  }

  @override
  String get kassaKitchenDismiss => 'Sakrij';

  @override
  String get tipGuestPays => 'Gost plaća';

  @override
  String get tipTip => 'Bakšiš';

  @override
  String get tipNone => 'Bez bakšiša';

  @override
  String tipToTerminal(String amount) {
    return 'Na terminal $amount';
  }

  @override
  String tipConfirm(String amount) {
    return 'Bakšiš $amount?';
  }

  @override
  String get tipConfirmYes => 'Da, tačno';

  @override
  String get tipConfirmNo => 'Promeni';

  @override
  String get tipTooLow => 'Iznos je manji od ukupnog.';

  @override
  String kassaTipDone(String amount) {
    return 'od toga bakšiš $amount';
  }

  @override
  String unclearTip(String amount) {
    return 'Od toga bakšiš $amount';
  }

  @override
  String get closeReasonTip => 'Bakšiš';

  @override
  String get splitWhole => 'Ceo iznos';

  @override
  String get splitPart => 'Deo gotovinom';

  @override
  String get splitCashPart => 'Deo u gotovini';

  @override
  String get splitRest => 'Ostatak karticom';

  @override
  String splitGo(String amount) {
    return 'Dalje na karticu $amount';
  }

  @override
  String get splitNeedCash => 'Unesi deo u gotovini.';

  @override
  String splitRestTooSmall(String amount) {
    return 'Ostatak karticom najmanje $amount.';
  }

  @override
  String splitCardFailed(String amount) {
    return 'Kartica nije naplaćena. Vrati $amount u gotovini ili pokušaj ponovo.';
  }

  @override
  String kassaCashPartDone(String amount) {
    return 'Deo u gotovini $amount';
  }

  @override
  String unclearCashPart(String amount) {
    return 'Deo u gotovini $amount je već naplaćen.';
  }

  @override
  String unclearReturnCash(String amount) {
    return 'Vrati $amount u gotovini.';
  }

  @override
  String bonsVoidMixedCash(String amount) {
    return 'Vrati $amount u gotovini.';
  }

  @override
  String bonsVoidCardBack(String amount) {
    return 'Vrati $amount preko SumUp-a.';
  }

  @override
  String bonsVoidCardBackTip(String amount, String tip) {
    return 'Vrati $amount preko SumUp-a, od toga bakšiš $tip.';
  }

  @override
  String bonsVoidCashIn(String amount) {
    return 'Dobijaš nazad $amount u gotovini.';
  }

  @override
  String bonsVoidVoucherBack(String code, String amount) {
    return 'Vaučer $code dobija nazad $amount.';
  }

  @override
  String bonsVoidVoucherSold(String code) {
    return 'Vaučer $code posle toga više ne važi. Uzmi vaučer nazad od kupca.';
  }

  @override
  String get discountTitle => 'Popust';

  @override
  String discountOn(String what) {
    return 'Popust na: $what';
  }

  @override
  String get discountWholeReceipt => 'ceo račun';

  @override
  String get discountReason => 'Razlog';

  @override
  String get discountReasonRegular => 'Stalni gost';

  @override
  String get discountReasonStaff => 'Zaposleni';

  @override
  String get discountReasonComplaint => 'Reklamacija';

  @override
  String get discountReasonPromotion => 'Akcija';

  @override
  String get discountReasonInvitation => 'Na račun kuće';

  @override
  String get discountHeight => 'Koliko';

  @override
  String get discountAmount => 'Iznos';

  @override
  String get discountNew => 'Novo';

  @override
  String get discountRemove => 'Ukloni';

  @override
  String get discountApply => 'Primeni';

  @override
  String get discountLineHint => 'Za jednu stavku dodirni tu stavku na računu.';

  @override
  String discountRowPercent(int percent, String reason) {
    return '−$percent % $reason';
  }

  @override
  String discountRowAmount(String reason) {
    return 'Popust $reason';
  }

  @override
  String get openAmountTitle => 'Slobodan iznos';

  @override
  String get openAmountAmount => 'Iznos';

  @override
  String get openAmountTax => 'Stopa PDV-a';

  @override
  String get openAmountAdd => 'Dodaj na račun';

  @override
  String get openAmountNeedTax => 'Izaberi stopu PDV-a';

  @override
  String openAmountLine(int percent) {
    return 'Razno $percent %';
  }

  @override
  String get closeDiscounts => 'Popusti';

  @override
  String get closeCardTip => 'Bakšiš karticom';

  @override
  String get closeCardAccount => 'Na kartični račun';

  @override
  String get bonsSubtotal => 'Međuzbir';

  @override
  String get bonsTipIncluded => 'od toga bakšiš';

  @override
  String get kassaMore => 'Više';

  @override
  String get kassaDepositReturn => 'Povrat kaucije';

  @override
  String get depositReturnTotal => 'Povrat';

  @override
  String get depositReturnAdd => 'Dodaj na račun';

  @override
  String kassaPayOut(String amount) {
    return 'Isplati $amount';
  }

  @override
  String get kassaDepositReturnDenied => 'Povrat kaucije ti nije odobren.';

  @override
  String get kassaPayOutDone => 'Isplati';

  @override
  String get kassaVoucher => 'Vaučer';

  @override
  String get voucherSell => 'Prodaj';

  @override
  String get voucherCheck => 'Proveri';

  @override
  String get voucherOther => 'Drugi iznos';

  @override
  String get voucherAdd => 'Dodaj na račun';

  @override
  String voucherRange(String min, String max) {
    return 'Od $min do $max';
  }

  @override
  String get voucherNotWithRedeem => 'Ovaj račun se plaća vaučerom.';

  @override
  String get voucherCode => 'Kod';

  @override
  String get voucherValue => 'Vrednost';

  @override
  String get voucherBalance => 'Stanje';

  @override
  String get voucherUnknown => 'Kasa ne poznaje ovaj vaučer.';

  @override
  String get voucherReadFailed => 'Nije uspelo. Pokušaj ponovo.';

  @override
  String get voucherStateActive => 'Važeći';

  @override
  String get voucherStateEmpty => 'Potrošen';

  @override
  String get voucherStateVoided => 'Storniran';

  @override
  String get voucherStateOverdrawn => 'Prekoračen';

  @override
  String get voucherIsTest => 'Probni vaučer';

  @override
  String get voucherMoveSale => 'Prodat';

  @override
  String get voucherMoveRedeem => 'Iskorišćen';

  @override
  String get voucherMoveVoidSale => 'Prodaja stornirana';

  @override
  String get voucherMoveVoidRedeem => 'Korišćenje stornirano';

  @override
  String get voucherMoveOther => 'Drugo knjiženje';

  @override
  String get voucherPrint => 'Štampaj vaučer';

  @override
  String get bonsVoidVoucherRedeemed =>
      'Vaučer je već iskorišćen. Ovaj račun ne može da se stornira.';

  @override
  String get bonsVoucherPrinted => 'Vaučer odštampan';

  @override
  String get kassaPayVoucher => 'Vaučer';

  @override
  String get voucherRedeemTitle => 'Iskoristi vaučer';

  @override
  String get voucherDue => 'Za plaćanje';

  @override
  String get voucherUse => 'Koristi se';

  @override
  String get voucherLeft => 'Ostaje na vaučeru';

  @override
  String voucherRedeemAll(String amount) {
    return 'Iskoristi $amount';
  }

  @override
  String voucherRedeemPart(String amount, String rest) {
    return 'Iskoristi $amount, ostatak $rest';
  }

  @override
  String get voucherEmpty => 'Ovaj vaučer je potrošen.';

  @override
  String get voucherVoided => 'Ovaj vaučer je storniran.';

  @override
  String get voucherTestOnly => 'Ovo je probni vaučer.';

  @override
  String get voucherLiveOnly => 'Ovaj vaučer ne važi u probnom radu.';

  @override
  String get voucherAlreadyOnReceipt => 'Ovaj vaučer je već na računu.';

  @override
  String get kassaDue => 'Još za plaćanje';

  @override
  String get kassaFinishVoucher => 'Završi vaučerom';

  @override
  String get kassaPaidByVoucher => 'Plaćeno vaučerom';

  @override
  String get voucherChanged => 'Stanje se promenilo. Proveri ponovo.';

  @override
  String unclearVoucherPart(String amount) {
    return 'Vaučerom $amount';
  }

  @override
  String voucherWithCode(String code) {
    return 'Vaučer $code';
  }

  @override
  String get invoiceButton => 'Faktura za firmu';

  @override
  String get invoiceRecipient => 'Faktura za';

  @override
  String get invoicePrint => 'Štampaj fakturu';

  @override
  String get invoiceChange => 'Promeni';

  @override
  String get invoicePrinted => 'Faktura odštampana.';

  @override
  String get invoiceHint400 =>
      'Preko 400 €: za fakturu su potrebni ime i adresa kupca.';

  @override
  String get customerPickerTitle => 'Izaberi poslovnog kupca';

  @override
  String get customerAll => 'Svi';

  @override
  String get customerNew => 'Novi kupac';

  @override
  String get customerEmpty => 'Još nema sačuvanih poslovnih kupaca.';

  @override
  String get customerFormTitle => 'Primalac fakture';

  @override
  String get customerName => 'Naziv firme';

  @override
  String get customerAddress1 => 'Ulica i broj';

  @override
  String get customerAddress2 => 'Poštanski broj i mesto';

  @override
  String get customerVatId => 'UID broj (ako postoji)';

  @override
  String get customerKeep => 'Sačuvaj kao poslovnog kupca';

  @override
  String get customerSave => 'Primeni';

  @override
  String get customerCancel => 'Otkaži';

  @override
  String get customerSaveFailed => 'Nije uspelo. Pokušaj ponovo.';

  @override
  String get customerNameMissing => 'Unesi naziv.';

  @override
  String get customerAddressMissing => 'Unesi adresu.';

  @override
  String get customerVatIdMissing =>
      'Preko 10.000 € faktura mora da sadrži UID broj kupca.';

  @override
  String get customerTooLong => 'Tekst je predugačak.';

  @override
  String get kassaReceiptQrCaption => 'Preuzmi račun na telefon';

  @override
  String get kassaPrintReceiptNow => 'Štampaj račun';

  @override
  String get kassaReceiptOfflinePrinted => 'Nema interneta, račun se štampa.';

  @override
  String get kassaReceiptOfflineLater =>
      'Nema interneta: digitalni račun biće dostupan kasnije.';

  @override
  String get bonsDeliveryTitle => 'Izdavanje';

  @override
  String get bonsDeliveryPrinted => 'Odštampan';

  @override
  String get bonsDeliveryDigital => 'Ponuđen digitalno';

  @override
  String get closeVoucherPaid => 'Plaćeno vaučerom';

  @override
  String get closeVoucherSold => 'Prodati vaučeri';

  @override
  String get closeDepositReturn => 'Povrat kaucije';

  @override
  String get closeTaxVouchers => 'od toga vaučeri';

  @override
  String get bonsPaymentVoucher => 'Vaučer';

  @override
  String get bonsFilterVoucher => 'Vaučer';

  @override
  String get bonsCashPaidOut => 'Isplaćeno u gotovini';

  @override
  String get bonsVoucherLeft => 'Preostalo stanje';

  @override
  String get tablesInstantSale => 'Brza naplata';

  @override
  String get tablesNewCounterOrder => 'Nova porudžbina za pult';

  @override
  String tablesTable(int number) {
    return 'Sto $number';
  }

  @override
  String tablesCounter(int number) {
    return 'Pult $number';
  }

  @override
  String tablesSince(String time) {
    return 'od $time';
  }

  @override
  String get tablesNotOrdered => 'Nije poručeno';

  @override
  String get tablesKitchenMissing => 'Nema kuhinjskog bona';

  @override
  String tablesHandheldReceiptMissing(int number, String name) {
    return 'Račun $number za $name sa ručnog uređaja nije odštampan.';
  }

  @override
  String tablesHandheldReceiptMissingPlain(int number) {
    return 'Račun $number sa ručnog uređaja nije odštampan.';
  }

  @override
  String get tablesInterim => 'Predračun';

  @override
  String get tablesCardPending => 'Plaćanje karticom u toku';

  @override
  String get tablesBackToTables => 'Stolovi';

  @override
  String get closeOrders => 'Porudžbine';

  @override
  String get closeOpenOrders => 'Otvorene porudžbine';

  @override
  String closeOpenOrdersHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count porudžbina ostaje otvoreno i biće tu i sutra.',
      few: '$count porudžbine ostaju otvorene i biće tu i sutra.',
      one: '$count porudžbina ostaje otvorena i biće tu i sutra.',
    );
    return '$_temp0';
  }

  @override
  String get closeCancelledBefore => 'Stornirano pre računa';

  @override
  String get orderOrdered => 'Poručeno';

  @override
  String get orderNew => 'Novo';

  @override
  String orderRound(int round, String time) {
    return 'Tura $round, $time';
  }

  @override
  String get orderPlace => 'Poruči';

  @override
  String get orderPay => 'Naplati';

  @override
  String orderLinePaid(int count) {
    return '$count plaćeno';
  }

  @override
  String get orderNewEmpty => 'Još ništa novo';

  @override
  String get orderClearNew => 'Isprazni';

  @override
  String get orderNewCleared => 'Nove stavke uklonjene';

  @override
  String orderKitchenMissing(String name) {
    return 'Kuhinjski bon za $name nije odštampan. Proveri u kuhinji.';
  }

  @override
  String get orderKitchenPrint => 'Štampaj';

  @override
  String get orderRoundReprint => 'Kuhinjski bon ponovo';

  @override
  String get orderReasonWrongEntry => 'Greškom otkucano';

  @override
  String get orderReasonGuestDeclined => 'Gost više ne želi';

  @override
  String get orderReasonSoldOut => 'Nema više';

  @override
  String get orderReasonComplaint => 'Reklamacija';

  @override
  String get orderReasonNotPaid => 'Nije plaćeno';

  @override
  String get orderCancelTitle => 'Storniraj';

  @override
  String orderCancelOpenCount(int count) {
    return '$count otvoreno';
  }

  @override
  String get orderCancelQuantity => 'Količina';

  @override
  String get orderCancelReason => 'Razlog';

  @override
  String get orderCancelConfirm => 'Storniraj';

  @override
  String get orderCancelAllOpen => 'Storniraj sve otvoreno';

  @override
  String orderCancelAllQuestion(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Stornirati sve otvorene komade ($count)?',
      one: 'Stornirati otvoreni komad?',
    );
    return '$_temp0 Ovo ne može da se poništi.';
  }

  @override
  String orderCancelAllNew(int count, String lines) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Uz to se briše $count stavki pod Novo: $lines.',
      few: 'Uz to se brišu $count stavke pod Novo: $lines.',
      one: 'Uz to se briše $count stavka pod Novo: $lines.',
    );
    return '$_temp0';
  }

  @override
  String get orderCancelAllConfirm => 'Storniraj sve';

  @override
  String get orderCancelBack => 'Nazad';

  @override
  String get orderCancelChefOnly => 'Samo šef stornira poručeno.';

  @override
  String get orderPayAll => 'Sve';

  @override
  String get orderPayAllHint => 'Sve otvoreno na jedan račun';

  @override
  String get orderPaySplit => 'Odvojeno';

  @override
  String get orderPaySplitHint => 'Komad po komad na više računa';

  @override
  String get orderSplitTitle => 'Odvojeno plaćanje';

  @override
  String get orderSplitTable => 'Na stolu';

  @override
  String get orderSplitBill => 'Ovaj račun';

  @override
  String get orderSplitTakeAll => 'Sve';

  @override
  String get orderSplitContinue => 'Dalje';

  @override
  String get orderSplitBack => 'Nazad';

  @override
  String get orderSplitTableEmpty => 'Sve je na ovom računu.';

  @override
  String get orderSplitBillEmpty =>
      'Dodirni komad na stolu da ga prebaciš ovde.';

  @override
  String orderSplitRow(
    int quantity,
    String details,
    String amount,
    String column,
    String target,
  ) {
    return '$quantity puta $details, $amount evra, $column, dodir premešta u $target';
  }

  @override
  String get orderPayBack => 'Nazad';

  @override
  String get orderPayNextBill => 'Sledeći račun';

  @override
  String get orderPayDone => 'Gotovo';

  @override
  String get orderPayChanged => 'Ova porudžbina se promenila. Izaberi ponovo.';

  @override
  String unclearOrderUnreadable(String name) {
    return 'Račun više ne može da se sastavi. Izaberi Ne: $name ostaje otvoren i može ponovo da se naplati. Ako je novac stigao na SumUp, prvo ga vrati u aplikaciji SumUp.';
  }

  @override
  String unclearOrderEffectPaidPrint(String name) {
    return 'Kasa beleži račun kao plaćanje karticom i štampa ga. Stavke za $name su tada plaćene.';
  }

  @override
  String unclearOrderEffectPaid(String name) {
    return 'Kasa beleži račun kao plaćanje karticom. Stavke za $name su tada plaćene.';
  }

  @override
  String unclearOrderEffectOpen(String name) {
    return 'Kasa odbacuje plaćanje. $name ostaje otvoren i može ponovo da se naplati; trenutni račun na kasi ostaje kakav jeste.';
  }

  @override
  String get orderInterim => 'Predračun';

  @override
  String get orderMoveTable => 'Promeni sto';

  @override
  String get orderOrderFirst => 'Prvo poruči.';

  @override
  String get orderNothingOpen => 'Ništa nije otvoreno.';

  @override
  String get orderInterimPrinting => 'Predračun se štampa …';

  @override
  String get orderInterimPrinted => 'Predračun odštampan.';

  @override
  String get orderInterimNotRecorded =>
      'Predračun je odštampan, ali nije upisan u dnevnik.';

  @override
  String get orderInterimFailed => 'Predračun nije uspeo. Pokušaj ponovo.';

  @override
  String get orderMoveNoFreeTable => 'Nema slobodnog stola.';

  @override
  String get bonsTabReceipts => 'Računi';

  @override
  String get bonsTabOrders => 'Porudžbine';

  @override
  String get bonsOrderOpen => 'otvorena';

  @override
  String get bonsOrderPaid => 'plaćena';

  @override
  String get bonsOrderCancelled => 'stornirana';

  @override
  String get bonsOrdersNone => 'Danas još nema porudžbina.';

  @override
  String get bonsOrderNothingSelected =>
      'Dodirni porudžbinu da vidiš njen dnevnik.';

  @override
  String get bonsLogOpened => 'Otvorena';

  @override
  String bonsLogRound(int round, String lines) {
    return 'Tura $round: $lines';
  }

  @override
  String bonsLogCancelled(String lines, String reason) {
    return 'Stornirano: $lines, $reason';
  }

  @override
  String bonsLogInterim(String amount) {
    return 'Predračun $amount';
  }

  @override
  String bonsLogMoved(String from, String to) {
    return '$from je sada $to';
  }

  @override
  String bonsLogPaid(int number, String amount) {
    return 'Plaćeno računom $number: $amount';
  }

  @override
  String bonsLogPaymentVoided(int number) {
    return 'Račun $number storniran';
  }

  @override
  String get bonsLogReopened => 'Ponovo otvorena';

  @override
  String get bonsLogClosed => 'Završena';

  @override
  String get bonsLogOther => 'Drugi unos';

  @override
  String get bonsLogBack => 'Nazad na dnevnik';

  @override
  String bonsVoidReopensAt(String name) {
    return 'Stavke će zatim ponovo biti otvorene za $name.';
  }

  @override
  String get bonsVoidReopensCounter =>
      'Stavke će zatim ponovo biti otvorene kao porudžbina za pult.';

  @override
  String get kitchenStationBar => 'BAR';

  @override
  String get kitchenStationSchank => 'ŠANK';

  @override
  String get kitchenStationGrill => 'ROŠTILJ';

  @override
  String get kitchenStationPizza => 'PICA';

  @override
  String get kitchenStationSushi => 'SUŠI';

  @override
  String get kitchenStationCold => 'HLADNA KUHINJA';

  @override
  String get kitchenStationDessert => 'DESERT';

  @override
  String get kitchenStationKitchen2 => 'KUHINJA 2';

  @override
  String kitchenCourseHold(int number) {
    return '$number. JELO: ČEKAJ';
  }

  @override
  String get kitchenCall => 'KRENI';

  @override
  String kitchenCourse(int number) {
    return '$number. jelo';
  }

  @override
  String get stationKitchen => 'Kuhinja';

  @override
  String get stationBar => 'Bar';

  @override
  String get stationSchank => 'Šank';

  @override
  String get stationGrill => 'Roštilj';

  @override
  String get stationPizza => 'Pica';

  @override
  String get stationSushi => 'Suši';

  @override
  String get stationCold => 'Hladna kuhinja';

  @override
  String get stationDessert => 'Desert';

  @override
  String get stationKitchen2 => 'Kuhinja 2';

  @override
  String stationSlipMissing(String station) {
    return 'Nema kuhinjskog bona: $station';
  }

  @override
  String stationNotPrinted(String stations) {
    return 'Kuhinjski bon nije odštampan: $stations';
  }

  @override
  String stationSlipMissingHint(String name, String station) {
    return 'Kuhinjski bon za $name nije odštampan. Proveri na stanici $station.';
  }

  @override
  String get stationAdd => 'Dodaj stanicu';

  @override
  String get stationSheetTitle => 'Stanica';

  @override
  String get stationPrints => 'Štampa';

  @override
  String get stationOwnPrinter => 'Sopstveni štampač';

  @override
  String get stationNoPrinter =>
      'Štampač nije podešen. Ova stanica neće dobijati kuhinjske bonove.';

  @override
  String get stationRemove => 'Ukloni stanicu';

  @override
  String stationRemoveQuestion(String name) {
    return 'Ukloniti stanicu $name? Njene kategorije se vraćaju kuhinji. Kuhinjski bonovi ove stanice koji još nedostaju biće sakriveni.';
  }

  @override
  String get stationRemoveConfirm => 'Ukloni';

  @override
  String get stationRemoveBack => 'Nazad';

  @override
  String stationRemoveBlocked(int count) {
    return 'Moguće tek kad nema otvorenih porudžbina. Otvoreno: $count.';
  }

  @override
  String get stationNone => 'Bez bona';

  @override
  String get stationCategories => 'Stanica po kategoriji';

  @override
  String get courseSetting => 'Redosled jela';

  @override
  String get courseSettingHelp =>
      'Poruči predjelo i glavno jelo zajedno. Kuhinja čeka dok ne pokreneš sledeće jelo.';

  @override
  String courseBlocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count porudžbina ima jelo koje čeka. Prvo ga pokreni.',
      few: '$count porudžbine imaju jelo koje čeka. Prvo ga pokreni.',
      one: '$count porudžbina ima jelo koje čeka. Prvo ga pokreni.',
    );
    return '$_temp0';
  }

  @override
  String get courseNext => 'Sledeće jelo';

  @override
  String courseNumber(int n) {
    return '$n. jelo';
  }

  @override
  String courseWaitingMark(int n) {
    return 'čeka · $n. jelo';
  }

  @override
  String get courseRemove => 'Ukloni razdelnik';

  @override
  String courseCall(int n) {
    return 'Pokreni $n. jelo';
  }

  @override
  String courseWaiting(int n) {
    return '$n. jelo čeka';
  }

  @override
  String courseCalledLog(int n) {
    return '$n. jelo pokrenuto';
  }

  @override
  String get courseCallFailed => 'Pokretanje nije sačuvano. Pokušaj ponovo.';

  @override
  String get soldOutToday => 'Danas rasprodato';

  @override
  String get soldOutBack => 'Ponovo ima';

  @override
  String get soldOutLabel => 'Rasprodato';

  @override
  String get soldOutLockToday => 'Blokiraj za danas';

  @override
  String soldOutCloseHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count artikala je danas rasprodato i sutra ih opet ima.',
      few: '$count artikla su danas rasprodata i sutra ih opet ima.',
      one: '$count artikal je danas rasprodat i sutra ga opet ima.',
    );
    return '$_temp0';
  }

  @override
  String get soldOutLockFailed => 'Stornirano. Artikal nije blokiran.';

  @override
  String openOrdersNotice(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count porudžbina je otvoreno',
      few: '$count porudžbine su otvorene',
      one: '$count porudžbina je otvorena',
    );
    return '$_temp0';
  }

  @override
  String get openOrdersOpen => 'Otvori';

  @override
  String get openOrdersBack => 'Nazad na kasu';

  @override
  String orderDoneToast(String name) {
    return '$name je završen.';
  }

  @override
  String get roomSectionTitle => 'Prostorije';

  @override
  String get roomEmptyHint => 'Više prostorija? Dodaj prvu.';

  @override
  String get roomAdd => 'Dodaj prostoriju';

  @override
  String get roomSheetTitle => 'Prostorija';

  @override
  String get roomFirstTable => 'Prvi sto';

  @override
  String get roomCount => 'Broj';

  @override
  String roomRange(int first, int last) {
    return 'Stolovi $first–$last';
  }

  @override
  String roomRangeOne(int number) {
    return 'Sto $number';
  }

  @override
  String get roomRemove => 'Ukloni prostoriju';

  @override
  String roomRemoveQuestion(String name) {
    return 'Ukloniti prostoriju $name?';
  }

  @override
  String get roomRemoveConfirm => 'Ukloni';

  @override
  String get roomRemoveBack => 'Nazad';

  @override
  String roomRemoveBlocked(int count) {
    return 'Moguće tek kad u ovoj prostoriji nema otvorenih porudžbina. Otvoreno: $count.';
  }

  @override
  String get roomTablesHint => 'Stolovi se podešavaju po prostorijama.';

  @override
  String get roomNameLokal => 'Lokal';

  @override
  String get roomNameGastgarten => 'Bašta';

  @override
  String get roomNameTerrasse => 'Terasa';

  @override
  String get roomNameBar => 'Bar';

  @override
  String get roomNameSaal => 'Sala';

  @override
  String get roomNameStueberl => 'Separe';

  @override
  String get roomNameWintergarten => 'Zimska bašta';

  @override
  String get roomNameOben => 'Sprat';

  @override
  String get roomNameKeller => 'Podrum';

  @override
  String get roomNameNebenraum => 'Sporedna sala';

  @override
  String roomTabBusy(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count stolova zauzeto',
      few: '$count stola zauzeta',
      one: '$count sto zauzet',
    );
    return '$name, $_temp0';
  }

  @override
  String get planArrange => 'Rasporedi';

  @override
  String get planArrangeDone => 'Gotovo';

  @override
  String get planArrangeHint => 'Dodirni sto, pa njegovo mesto.';

  @override
  String get planNoSpace => 'Ovde nema mesta.';

  @override
  String get planShapeSquare => 'Kvadrat';

  @override
  String get planShapeRound => 'Okrugao';

  @override
  String get planShapeWide => 'Vodoravan';

  @override
  String get planShapeTall => 'Uspravan';

  @override
  String get planTakeOut => 'Ukloni iz plana';

  @override
  String get planSelected => 'izabran';

  @override
  String planCell(int column, int row) {
    return 'Kolona $column, red $row';
  }

  @override
  String get allergenRowLabel => 'Alergeni';

  @override
  String get allergenNotRecorded => 'Nije uneto';

  @override
  String get allergenNone => 'Nema';

  @override
  String get allergenSave => 'Sačuvaj';

  @override
  String get allergenSaveNone => 'Sačuvaj: bez alergena';

  @override
  String get allergenReset => 'Vrati na „Nije uneto“';

  @override
  String get allergenResetQuestion =>
      'Obrisati unete alergene? Artikal će ponovo biti na „Nije uneto“.';

  @override
  String get allergenResetBack => 'Nazad';

  @override
  String get allergenResetConfirm => 'Obriši';

  @override
  String get allergenBack => 'Nazad';

  @override
  String get allergenNameA => 'Žitarice sa glutenom';

  @override
  String get allergenNameB => 'Rakovi';

  @override
  String get allergenNameC => 'Jaja';

  @override
  String get allergenNameD => 'Riba';

  @override
  String get allergenNameE => 'Kikiriki';

  @override
  String get allergenNameF => 'Soja';

  @override
  String get allergenNameG => 'Mleko ili laktoza';

  @override
  String get allergenNameH => 'Orašasti plodovi';

  @override
  String get allergenNameL => 'Celer';

  @override
  String get allergenNameM => 'Senf';

  @override
  String get allergenNameN => 'Susam';

  @override
  String get allergenNameO => 'Sulfiti';

  @override
  String get allergenNameP => 'Lupina';

  @override
  String get allergenNameR => 'Mekušci';

  @override
  String get allergenPrint => 'Štampaj listu alergena';

  @override
  String get allergenPrinted => 'Lista alergena odštampana.';

  @override
  String get allergenSoldOutNone =>
      'Nijedan od 14 glavnih alergena (prema jelovniku)';

  @override
  String get allergenSoldOutUnknown => 'Alergeni nisu uneti';

  @override
  String get stationPrinterSearch => 'Traži štampače';

  @override
  String get handOverTable => 'Predaj sto';

  @override
  String get handOverCounter => 'Predaj porudžbinu';

  @override
  String get handOverLocked => 'Plaćanje karticom u toku.';

  @override
  String get handOverChef => 'Prava šefa';

  @override
  String handOverDone(String name, String to) {
    return '$to sada vodi $name.';
  }

  @override
  String get handOverFailed => 'Nije uspelo. Pogledaj ponovo.';

  @override
  String orderLogHandedOver(String from, String to) {
    return 'Predato: $from → $to';
  }

  @override
  String get staffCardTitle => 'Zaposleni';

  @override
  String get staffCardAccess => 'Ko sme da otvori zauzet sto?';

  @override
  String get staffCardAccessOwn => 'Samo zaduženi';

  @override
  String get staffCardLogout => 'Odjava posle svake porudžbine';

  @override
  String get staffCardLogoutHelp =>
      'Posle poručivanja i posle naplate kasa ponovo traži PIN.';

  @override
  String get staffCardTipPayout => 'Bakšiš sa kartice se isplaćuje u gotovini';

  @override
  String get staffCardTipPayoutHelp =>
      'Obračun ga tada odbija od „Gotovina za predaju“.';

  @override
  String tablesNotYours(String name, String owner) {
    return '$owner vodi $name.';
  }

  @override
  String get tablesFilterAll => 'Svi';

  @override
  String get tablesFilterMine => 'Moji';

  @override
  String get settlementTitle => 'Obračun';

  @override
  String get settlementMine => 'Moj obračun';

  @override
  String get settlementTotal => 'Ukupno';

  @override
  String get settlementCardTip => 'Bakšiš karticom';

  @override
  String get settlementOpen => 'Još otvoreno';

  @override
  String settlementOpenTables(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count stolova',
      few: '$count stola',
      one: '$count sto',
    );
    return '$_temp0';
  }

  @override
  String get settlementHandOverAll => 'Predaj sve';

  @override
  String get settlementPrinted => 'Obračun odštampan.';

  @override
  String get settlementCashDue => 'Gotovina za predaju';

  @override
  String settlementTipOwed(String amount) {
    return 'Dobijaš još $amount bakšiša.';
  }

  @override
  String settlementTipOwedFor(String name, String amount) {
    return '$name dobija još $amount bakšiša.';
  }

  @override
  String get settlementStaffToday => 'Zaposleni danas';

  @override
  String handOverAllDone(int count, String to) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count stolova',
      few: '$count stola',
      one: '$count sto',
    );
    return '$to sada vodi $_temp0.';
  }

  @override
  String handOverAllSkipped(int n) {
    return 'Nije predato: $n (plaćanje karticom u toku).';
  }

  @override
  String get setupHandheld => 'Poveži kao ručni uređaj';

  @override
  String get setupHandheldHint => 'Kodom sa kase';

  @override
  String get handheldScanHint =>
      'Skeniraj kod na kasi: Podešavanja, Ručni uređaji, Poveži ručni uređaj.';

  @override
  String get handheldBack => 'Nazad';

  @override
  String get handheldConnecting => 'Povezivanje …';

  @override
  String handheldPaired(String name, int number) {
    return 'Povezano sa: $name. Ovaj uređaj je Ručni uređaj $number.';
  }

  @override
  String get handheldUnreachable => 'Kasa nije dostupna na ovoj Wi-Fi mreži.';

  @override
  String get handheldCodeExpired =>
      'Kod više ne važi. Prikaži novi kod na kasi.';

  @override
  String handheldNeedsVersion(String version) {
    return 'Ovaj ručni uređaj treba verziju $version.';
  }

  @override
  String get handheldCameraDenied => 'Kassa nema dozvolu da koristi kameru.';

  @override
  String get handheldCameraRetry => 'Ponovo';

  @override
  String get handheldScanAgain => 'Skeniraj ponovo';

  @override
  String handheldNumber(int number) {
    return 'Ručni uređaj $number';
  }

  @override
  String linkOnline(String name) {
    return 'Povezano sa: $name';
  }

  @override
  String get linkConnecting => 'Povezivanje …';

  @override
  String get linkOffline => 'Nema veze sa kasom';

  @override
  String get handheldCardTitle => 'Ručni uređaji';

  @override
  String get handheldCardHelp =>
      'Konobari poručuju za stolom preko telefona. Kasa mora da ostane uključena.';

  @override
  String get handheldCardPair => 'Poveži ručni uređaj';

  @override
  String get handheldCardConnected => 'povezan';

  @override
  String handheldCardLastSeen(String time) {
    return 'poslednji put u $time';
  }

  @override
  String get handheldCardNeverSeen => 'nije povezan';

  @override
  String get handheldCardListenError =>
      'Kasa ne može da prima veze na Wi-Fi mreži. Ručni uređaji se trenutno ne povezuju.';

  @override
  String get handheldCardRemove => 'Ukloni';

  @override
  String handheldCardRemoved(int number) {
    return 'Ručni uređaj $number uklonjen.';
  }

  @override
  String handheldCardNowConnected(int number) {
    return 'Ručni uređaj $number je povezan.';
  }

  @override
  String get handheldPairHint =>
      'Na ručnom uređaju otvori aplikaciju Kassa, dodirni „Poveži kao ručni uređaj“ i skeniraj ovaj kod.';

  @override
  String get handheldPairValid => 'Kod važi pet minuta i za jedan uređaj.';

  @override
  String get handheldPairClose => 'Zatvori';

  @override
  String get handheldPairNoWifi => 'Kasa nije ni na jednoj Wi-Fi mreži.';

  @override
  String get handheldPairExpired => 'Kod je istekao.';

  @override
  String get handheldPairNewCode => 'Novi kod';

  @override
  String get handheldPairFailed => 'Kod nije mogao da se napravi.';

  @override
  String get handheldPairQr => 'QR kod za povezivanje ručnog uređaja';

  @override
  String handheldPinPaused(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Previše pogrešnih PIN-ova. Još $n sekundi.',
      few: 'Previše pogrešnih PIN-ova. Još $n sekunde.',
      one: 'Previše pogrešnih PIN-ova. Još $n sekunda.',
    );
    return '$_temp0';
  }

  @override
  String get handheldLogout => 'Odjavi se';

  @override
  String get handheldCounterNew => 'Porudžbina za pult';

  @override
  String handheldSlipMissing(String name) {
    return 'Nema kuhinjskog bona: $name';
  }

  @override
  String handheldNewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count artikala pod Novo',
      few: '$count artikla pod Novo',
      one: '$count artikal pod Novo',
    );
    return '$_temp0';
  }

  @override
  String get handheldTabMenu => 'Jelovnik';

  @override
  String handheldTabOrdered(int count) {
    return 'Poručeno ($count)';
  }

  @override
  String get handheldSending => 'Šalje se …';

  @override
  String handheldPlaced(String name) {
    return '$name: poručeno.';
  }

  @override
  String get handheldRefusedMenuChanged =>
      'Jelovnik se promenio. Proveri i ponovo poruči.';

  @override
  String handheldRefusedSoldOut(String names) {
    return 'Rasprodato: $names.';
  }

  @override
  String handheldRefusedNotOnMenu(String names) {
    return 'Više nije na jelovniku: $names.';
  }

  @override
  String handheldRefusedLocked(String name) {
    return 'Za $name je u toku plaćanje karticom.';
  }

  @override
  String get handheldRefusedChanged => 'Sto se promenio.';

  @override
  String get handheldRefusedFailed =>
      'Kasa nije mogla to da sačuva. Pokušaj ponovo.';

  @override
  String get handheldRefusedNotAllowed => 'Ovo nije dozvoljeno.';

  @override
  String get handheldRefusedNoPrinter => 'Na kasi nije podešen štampač računa.';

  @override
  String get handheldRefusedNothing => 'Pod Novo nema ničega.';

  @override
  String handheldLineRemoved(String name) {
    return 'Uklonjeno: $name.';
  }

  @override
  String handheldRefusedTableTaken(String name) {
    return '$name je zauzet.';
  }

  @override
  String get handheldNoAnswer =>
      'Nema odgovora od kase. Važi ono što je prikazano.';

  @override
  String handheldInterimSent(String name) {
    return 'Predračun za $name se štampa na kasi.';
  }

  @override
  String handheldInterimFailed(String name) {
    return 'Predračun za $name nije odštampan.';
  }

  @override
  String get handheldOrderedEmpty => 'Još ništa nije poručeno.';

  @override
  String handheldStaleAt(String time) {
    return 'Stanje od $time';
  }

  @override
  String get handheldPlaceWaiting => 'Još nije u kuhinji. Čeka se kasa …';

  @override
  String get handheldInDoubt =>
      'Da li je porudžbina stigla, videće se čim kasa odgovori.';

  @override
  String handheldNotPlacedYet(String name) {
    return 'Za $name još nije poručeno. Ponovo dodirni „Poruči“.';
  }

  @override
  String handheldCheckIfPlaced(String name) {
    return 'Proveri na kasi da li je za $name poručeno.';
  }

  @override
  String get handheldNotFound =>
      'Kasa nije pronađena. Da li je kasa uključena i na istoj Wi-Fi mreži?';

  @override
  String get handheldSearchAgain => 'Traži ponovo';

  @override
  String get handheldRescan => 'Skeniraj novi kod';

  @override
  String get handheldRemoved =>
      'Ovaj ručni uređaj više nije prijavljen na kasi.';

  @override
  String get handheldTryAgain => 'Pokušaj ponovo';

  @override
  String get handheldSignInAgain => 'Prijavi se ponovo.';

  @override
  String get handheldRefusedCounting =>
      'Kasa upravo radi dnevni zaključak. Sačekaj malo.';

  @override
  String get handheldPayAtRegister => 'Naplati na kasi.';

  @override
  String get handheldPayTooLittle => 'Primljeno je manje od iznosa.';

  @override
  String get handheldPayOpen => 'Otvoreno';

  @override
  String handheldSplitCount(int chosen, int open) {
    return '$chosen od $open';
  }

  @override
  String handheldSplitSum(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count komada',
      few: '$count komada',
      one: '$count komad',
    );
    return 'Ovaj račun: $_temp0';
  }

  @override
  String get handheldSplitLess => 'Jedan komad nazad';

  @override
  String get handheldPayBooking => 'Knjiži se …';

  @override
  String get handheldPayWaiting => 'Čeka se kasa …';

  @override
  String get handheldCardAtRegister => 'Kartica samo na kasi.';

  @override
  String get handheldPaidPrinting => 'Račun se štampa na kasi.';

  @override
  String get handheldPaidOfflinePrinting =>
      'Nema interneta. Račun se štampa na kasi.';

  @override
  String get handheldPaidPrintAtRegister => 'Odštampaj račun na kasi.';

  @override
  String get handheldPayNotStored =>
      'Ručni uređaj nije mogao da sačuva plaćanje. Naplati na kasi.';

  @override
  String get handheldPaidScan => 'Gost skenira kod.';

  @override
  String handheldPaidTitle(String name, int number) {
    return '$name · Račun $number';
  }

  @override
  String handheldPaidDone(String name) {
    return '$name: plaćeno.';
  }

  @override
  String get handheldPayInDoubt =>
      'Da li je plaćanje proknjiženo, videće se čim kasa odgovori.';

  @override
  String handheldPayLineSent(String name) {
    return '$name: da li je plaćanje proknjiženo, videće se čim kasa odgovori.';
  }

  @override
  String handheldPayLinePaid(String name, String change) {
    return '$name: plaćeno. Kusur $change';
  }

  @override
  String handheldPayLineNotPaid(String name) {
    return 'Za $name još nije plaćeno. Ponovo dodirni „Završi“.';
  }

  @override
  String handheldPayLineCheck(String name) {
    return 'Proveri na kasi da li je za $name plaćeno.';
  }

  @override
  String get handheldPayLineShow => 'Prikaži račun';

  @override
  String get handheldPayLineOk => 'Razumem';

  @override
  String handheldPayLineMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+ još $count',
    );
    return '$_temp0';
  }

  @override
  String get handheldSettlementReload => 'Osveži';

  @override
  String get handheldSettlementNoAnswer => 'Nema odgovora od kase.';

  @override
  String get handheldSettlementPrinting => 'Obračun se štampa na kasi.';

  @override
  String settingsVersionImbiss(String version) {
    return 'Kassa Imbiss verzija $version';
  }

  @override
  String settingsVersionGastro(String version) {
    return 'Kassa Gastro verzija $version';
  }

  @override
  String get stockTitle => 'Magacin';

  @override
  String get stockViewStock => 'Stanje';

  @override
  String get stockViewShopping => 'Za nabavku';

  @override
  String stockViewShoppingCount(int count) {
    return 'Za nabavku ($count)';
  }

  @override
  String get stockViewRecipes => 'Recepti';

  @override
  String get stockNew => 'Nova roba';

  @override
  String get stockNewTitle => 'Naziv robe';

  @override
  String get stockNext => 'Dalje';

  @override
  String get stockUnitTitle => 'Jedinica';

  @override
  String get stockUnitQuestion => 'Kako se ova roba broji?';

  @override
  String get stockUnitPiece => 'Komad';

  @override
  String get stockUnitPieceHelp => 'Lepinje, limenke, flaše';

  @override
  String get stockUnitKg => 'Kilogram';

  @override
  String get stockUnitKgHelp => 'Meso, salata, pirinač (recept u g)';

  @override
  String get stockUnitLiter => 'Litar';

  @override
  String get stockUnitLiterHelp => 'Sos, ulje (recept u ml)';

  @override
  String get stockSymbolPiece => 'kom.';

  @override
  String get stockEmptyTitle => 'Još nema robe';

  @override
  String get stockEmptyBody =>
      'Dodaj sastojke i pića. Svaka prodaja ih onda skida po receptu.';

  @override
  String get stockStatusEmpty => 'Nema';

  @override
  String get stockStatusLow => 'Nabaviti';

  @override
  String get stockDelivery => 'Isporuka';

  @override
  String get stockCounted => 'Prebrojano';

  @override
  String get stockWaste => 'Bačeno';

  @override
  String get stockEntryDelivery => 'Koliko je stiglo?';

  @override
  String get stockEntryCount => 'Koliko ima?';

  @override
  String get stockEntryWaste => 'Koliko je otišlo?';

  @override
  String stockCountHelp(String amount) {
    return 'Do sada: $amount';
  }

  @override
  String get stockMin => 'Minimalno stanje';

  @override
  String get stockMinHelp =>
      'Ako stanje padne ispod toga, roba ide na spisak za kupovinu.';

  @override
  String get stockTarget => 'Dopuni do';

  @override
  String get stockTargetHelp =>
      'Toliko treba da ima posle kupovine. Bez unosa: duplo od minimalnog stanja.';

  @override
  String get stockPack => 'Pakovanje';

  @override
  String get stockPackHelp =>
      'Toliko ima u jednoj gajbi ili pakovanju. Spisak zaokružuje na cela pakovanja.';

  @override
  String get stockNotSet => 'Nije podešeno';

  @override
  String get stockUnitLocked =>
      'Jedinica se posle prvog knjiženja više ne može menjati.';

  @override
  String get stockUsedIn => 'Koristi se u';

  @override
  String get stockUsedNowhere => 'Još nije ni u jednom receptu.';

  @override
  String get stockRemove => 'Ukloni robu';

  @override
  String stockRemoved(String name) {
    return '$name je uklonjen.';
  }

  @override
  String get stockRename => 'Promeni naziv';

  @override
  String stockDeliveredToast(String name, String amount) {
    return '$name: isporučeno $amount.';
  }

  @override
  String stockCountedToast(String name, String amount) {
    return '$name: prebrojano $amount.';
  }

  @override
  String stockWasteToast(String name, String amount) {
    return '$name: bačeno $amount.';
  }

  @override
  String get stockShoppingEmpty => 'Sve je tu.';

  @override
  String get stockShoppingEmptyBody => 'Ništa nije ispod minimalnog stanja.';

  @override
  String stockShoppingStock(String amount) {
    return 'Stanje $amount';
  }

  @override
  String stockShoppingBuy(String amount) {
    return 'Kupiti: $amount';
  }

  @override
  String get stockShoppingNoAmount => 'Odredi količinu';

  @override
  String get stockDelivered => 'Stiglo';

  @override
  String get stockPrint => 'Štampaj spisak za kupovinu';

  @override
  String get stockPrinted => 'Spisak za kupovinu je odštampan.';

  @override
  String get stockRecipeOptions => 'Izbor';

  @override
  String get stockRecipeNone => 'Bez recepta';

  @override
  String get stockRecipeNothing => 'Ovde nema ničeg';

  @override
  String get stockRecipeNothingBody => 'Artikle dodaješ u delu Artikli.';

  @override
  String get stockCountSelf => 'Broji se sam';

  @override
  String get stockCountSelfHelp =>
      'Za pića: svaki prodati komad skida 1 komad.';

  @override
  String stockCountSelfCategory(int count) {
    return 'Cela kategorija se broji sama ($count)';
  }

  @override
  String stockCountSelfDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Dodato $count roba.',
      few: 'Dodate $count robe.',
      one: 'Dodata $count roba.',
    );
    return '$_temp0';
  }

  @override
  String get stockRecipeItemHint => 'Skida se pri svakoj prodaji.';

  @override
  String get stockRecipeOptionHint => 'Skida se kada je ovaj izbor odabran.';

  @override
  String get stockAddIngredient => 'Dodaj sastojak';

  @override
  String get stockPickTitle => 'Koja roba?';

  @override
  String get stockPickEmpty => 'Sva roba je već u receptu.';

  @override
  String stockEntryRecipe(String name) {
    return 'Količina po porciji za $name';
  }

  @override
  String stockIngredientRemove(String name) {
    return 'Ukloni $name';
  }

  @override
  String stockIngredientRemoved(String name) {
    return '$name je uklonjen iz recepta.';
  }
}
