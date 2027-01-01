// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'l10n.dart';

// ignore_for_file: type=lint

/// The translations for Croatian (`hr`).
class L10nHr extends L10n {
  L10nHr([String locale = 'hr']) : super(locale);

  @override
  String get languageSectionTitle => 'Jezik';

  @override
  String get languageSheetTitle => 'Jezik';

  @override
  String get languageChangeLabel => 'Promijeni jezik';

  @override
  String get loginTitle => 'Unesi PIN';

  @override
  String get loginHint => 'Svatko ima svoj PIN';

  @override
  String get loginWrongPin => 'Blagajna ne poznaje ovaj PIN.';

  @override
  String get loginFailed => 'Nije uspjelo. Pokušaj ponovno.';

  @override
  String loginDigitsEntered(int filled) {
    return 'Uneseno $filled od 4 znamenke';
  }

  @override
  String get shellTabKassa => 'Blagajna';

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
    return 'Promijeni djelatnika, trenutno: $name';
  }

  @override
  String get shellSettings => 'Postavke';

  @override
  String get uiUndo => 'Poništi';

  @override
  String get uiKeypadComma => 'Zarez';

  @override
  String get uiKeypadDot => 'Točka';

  @override
  String get uiKeypadDelete => 'Obriši zadnju znamenku';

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
      one: '$count artikl',
    );
    return '$_temp0';
  }

  @override
  String kassaCategoryLabel(String name, String items) {
    return '$name, $items';
  }

  @override
  String get kassaFavorites => 'Favoriti';

  @override
  String get kassaWithImages => 'Sa slikama';

  @override
  String get kassaCompact => 'Kompaktno';

  @override
  String get kassaPlusDeposit => '+ ambalaža';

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
  String get kassaEmptyTitle => 'Još ništa nije uneseno';

  @override
  String get kassaEmptyHint =>
      'Dodirni artikl. Svaki dodir stavlja ga jednom na račun.';

  @override
  String get kassaTotal => 'Ukupno';

  @override
  String kassaDepositIncluded(String amount) {
    return 'od toga ambalaža $amount';
  }

  @override
  String kassaTaxIncluded(String amount) {
    return 'uklj. $amount PDV-a';
  }

  @override
  String get kassaCash => 'Gotovina';

  @override
  String get kassaCard => 'Kartica';

  @override
  String get kassaCardNotSetUp => 'nije postavljeno';

  @override
  String get kassaCardLoggedOut => 'nije prijavljeno';

  @override
  String get kassaCardNoInternet => 'nema interneta';

  @override
  String kassaCardFrom(String amount) {
    return 'od $amount';
  }

  @override
  String get kassaCancel => 'Odustani';

  @override
  String get kassaAddToReceipt => 'Dodaj na račun';

  @override
  String kassaStillToChoose(String groups) {
    return 'Još odaberi: $groups';
  }

  @override
  String get kassaPickOne => 'odaberi jedno';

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
  String get kassaPleaseChoose => 'Odaberi';

  @override
  String kassaChosenCount(int count) {
    return 'Odabrano: $count';
  }

  @override
  String kassaOptionChosen(String name) {
    return '$name, odabrano';
  }

  @override
  String get kassaPayCashTitle => 'Plaćanje gotovinom';

  @override
  String get kassaBackToReceipt => 'Natrag na račun';

  @override
  String get kassaAmountDue => 'Za plaćanje';

  @override
  String get kassaGiven => 'Primljeno';

  @override
  String get kassaExact => 'Točno';

  @override
  String get kassaOtherAmount => 'Drugi iznos';

  @override
  String get kassaShowSuggestions => 'Prikaži prijedloge';

  @override
  String get kassaStillMissing => 'Nedostaje';

  @override
  String get kassaChange => 'Ostatak';

  @override
  String get kassaSaveFailed => 'Račun nije spremljen. Pokušaj ponovno.';

  @override
  String get kassaFinish => 'Završi';

  @override
  String get kassaFinishAndPrint => 'Završi i ispiši račun';

  @override
  String get kassaWaitingForCard => 'Čeka se kartica';

  @override
  String get kassaCardHint => 'Kupac prislanja karticu ili mobitel na uređaj.';

  @override
  String get kassaPaid => 'Plaćeno';

  @override
  String kassaReceiptNumber(int number) {
    return 'Račun br. $number';
  }

  @override
  String get kassaPaidExact => 'Plaćeno točno';

  @override
  String get kassaGiveChange => 'Vrati ostatak';

  @override
  String get kassaGiveChangeFromDrawer => 'Vrati ostatak iz ladice';

  @override
  String get kassaPaidByCard => 'Plaćeno karticom';

  @override
  String get kassaNextCustomer => 'Sljedeći kupac';

  @override
  String get kassaPrinting => 'Ispisuje se račun …';

  @override
  String get kassaPrinted => 'Račun ispisan';

  @override
  String get kassaPrintAgain => 'Ispiši ponovno';

  @override
  String get cardAlreadyRunning => 'Plaćanje karticom već je u tijeku.';

  @override
  String get cardEmptyReceipt => 'Račun je prazan.';

  @override
  String cardMinimum(String amount) {
    return 'Plaćanje karticom moguće je tek od $amount.';
  }

  @override
  String get cardNotStarted => 'Plaćanje karticom nije se moglo pokrenuti.';

  @override
  String get cardDeclined => 'Plaćanje karticom nije dovršeno.';

  @override
  String get cardCancelled => 'Plaćanje karticom prekinuto.';

  @override
  String get cardNoInternet =>
      'Nema interneta. Plaćanje karticom trenutačno nije moguće.';

  @override
  String get cardNotLoggedIn =>
      'SumUp nije prijavljen. Prijavi se u postavkama.';

  @override
  String get cardNoReader =>
      'Nije povezan čitač kartica. Poveži ga u postavkama.';

  @override
  String get cardPermission =>
      'Kassa treba dopuštenje za Bluetooth i lokaciju.';

  @override
  String get cardFailed => 'Plaćanje karticom nije uspjelo.';

  @override
  String cardFailedDetail(String detail) {
    return 'Plaćanje karticom nije uspjelo. ($detail)';
  }

  @override
  String get printNotSetUp => 'Nije postavljen pisač računa.';

  @override
  String get printUnreachable =>
      'Pisač nije spreman. Je li uključen i povezan?';

  @override
  String get printNoPermission =>
      'Kassa ne smije koristiti pisač. Daj dopuštenje.';

  @override
  String get printPaperOut => 'Pisač nije spreman. Nema papira.';

  @override
  String get printCoverOpen => 'Pisač nije spreman. Poklopac je otvoren.';

  @override
  String get printTimeout => 'Pisač nije spreman. Ne odgovara.';

  @override
  String outageTitle(String since) {
    return 'Potpis ne radi od $since';
  }

  @override
  String get outageSellOn => 'Možeš normalno nastaviti prodavati.';

  @override
  String get outageKeepsWorking => 'Blagajna i dalje radi. Javi šefu.';

  @override
  String get outageRejected =>
      'A-Trust je odbio pristupne podatke. Pozovi šefa.';

  @override
  String get outageNotYet => 'Još ne radi.';

  @override
  String get outageBack => 'Potpis ponovno radi.';

  @override
  String get outageRetry => 'Provjeri ponovno';

  @override
  String get outageRepin => 'Ponovno unesi PIN';

  @override
  String get unclearTitle => 'Je li ovo plaćanje karticom uspjelo?';

  @override
  String unclearStarted(String time, String name) {
    return 'Pokrenuto u $time – $name';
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
    return 'Blagajna nije dobila odgovor od SumUpa. U aplikaciji SumUp pod Prodaja provjeri je li iznos od $amount stigao u $time.';
  }

  @override
  String get unclearUnreadable =>
      'Račun se više ne može složiti jer se jelovnik promijenio. Odaberi Ne. Ako je novac stigao na SumUp, vrati ga u aplikaciji SumUp i naplati ponovno.';

  @override
  String get unclearFailed => 'Nije uspjelo. Pokušaj ponovno.';

  @override
  String get unclearYes => 'Da, stiglo je';

  @override
  String get unclearNo => 'Ne, nije stiglo';

  @override
  String get unclearEffectPaidPrint =>
      'Blagajna bilježi račun kao plaćanje karticom i ispisuje ga.';

  @override
  String get unclearEffectPaid =>
      'Blagajna bilježi račun kao plaćanje karticom.';

  @override
  String get unclearEffectRestore =>
      'Blagajna odbacuje plaćanje i vraća artikle na račun.';

  @override
  String get unclearEffectDiscard =>
      'Blagajna odbacuje plaćanje. Trenutačni račun ostaje kakav jest.';

  @override
  String get unclearConfirm => 'Potvrdi';

  @override
  String get unclearBack => 'Natrag';

  @override
  String get dateMonthJanuary => 'siječnja';

  @override
  String get dateMonthFebruary => 'veljače';

  @override
  String get dateMonthMarch => 'ožujka';

  @override
  String get dateMonthApril => 'travnja';

  @override
  String get dateMonthMay => 'svibnja';

  @override
  String get dateMonthJune => 'lipnja';

  @override
  String get dateMonthJuly => 'srpnja';

  @override
  String get dateMonthAugust => 'kolovoza';

  @override
  String get dateMonthSeptember => 'rujna';

  @override
  String get dateMonthOctober => 'listopada';

  @override
  String get dateMonthNovember => 'studenoga';

  @override
  String get dateMonthDecember => 'prosinca';

  @override
  String get dateWeekdayMonday => 'Ponedjeljak';

  @override
  String get dateWeekdayTuesday => 'Utorak';

  @override
  String get dateWeekdayWednesday => 'Srijeda';

  @override
  String get dateWeekdayThursday => 'Četvrtak';

  @override
  String get dateWeekdayFriday => 'Petak';

  @override
  String get dateWeekdaySaturday => 'Subota';

  @override
  String get dateWeekdaySunday => 'Nedjelja';

  @override
  String get dateWeekdayShortMonday => 'Pon';

  @override
  String get dateWeekdayShortTuesday => 'Uto';

  @override
  String get dateWeekdayShortWednesday => 'Sri';

  @override
  String get dateWeekdayShortThursday => 'Čet';

  @override
  String get dateWeekdayShortFriday => 'Pet';

  @override
  String get dateWeekdayShortSaturday => 'Sub';

  @override
  String get dateWeekdayShortSunday => 'Ned';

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
  String get bonsChooseDay => 'Odaberi dan';

  @override
  String get bonsNoneThatDay => 'Tog dana nema računa.';

  @override
  String get bonsNoneToday => 'Danas još nema računa.';

  @override
  String get bonsNoneForFilter => 'Nema računa za ovaj filtar.';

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
  String get bonsKindMonth => 'Mjesečni račun';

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
  String get bonsPrint => 'Ispiši';

  @override
  String get bonsVoid => 'Storniraj';

  @override
  String get bonsNothingSelected => 'Dodirni račun da ga pogledaš.';

  @override
  String bonsTime(String time) {
    return '$time h';
  }

  @override
  String get bonsDeposit => 'Povratna naknada';

  @override
  String bonsTaxRate(int percent) {
    return '$percent % PDV';
  }

  @override
  String get bonsPayment => 'Plaćanje';

  @override
  String bonsVoidOf(String number) {
    return 'Storno računa br. $number';
  }

  @override
  String bonsVoidedBy(String name) {
    return 'Stornirao/la: $name';
  }

  @override
  String bonsCreatedBy(String name) {
    return 'Izradio/la: $name';
  }

  @override
  String bonsRungUpBy(String name) {
    return 'Unio/la: $name';
  }

  @override
  String get bonsVoidedNotCounted =>
      'Stornirano. Ovaj račun ne ulazi u promet.';

  @override
  String bonsVoidedByNotCounted(String name) {
    return 'Stornirao/la: $name. Ovaj račun ne ulazi u promet.';
  }

  @override
  String bonsCashBoxId(String id) {
    return 'ID blagajne $id';
  }

  @override
  String get bonsTestReceipt => 'Testni račun';

  @override
  String get bonsDeviceFailed => 'Sigurnosni uređaj u kvaru';

  @override
  String get bonsOutageTitle => 'Ispad sigurnosnog uređaja';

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
  String get bonsProbeSignature => 'Testni račun s probnim potpisom.';

  @override
  String get bonsQrOnPaper => 'QR kod nalazi se i na ispisanom računu.';

  @override
  String get bonsVoidFailed => 'Storno nije spremljen. Pokušaj ponovno.';

  @override
  String get bonsVoidOlderThanProbe =>
      'Ovaj je račun stariji od probnog potpisa i ne može se stornirati.';

  @override
  String get bonsVoidFromTestTime =>
      'Ovaj je račun iz probnog razdoblja i ne može se stornirati.';

  @override
  String bonsVoidQuestion(int number) {
    return 'Stvarno stornirati račun br. $number?';
  }

  @override
  String bonsVoidCashBack(String amount) {
    return 'Vraćaš $amount u gotovini.';
  }

  @override
  String get bonsVoidCardHint =>
      'Novac se ne vraća sam. Vrati plaćanje u aplikaciji SumUp.';

  @override
  String get bonsVoidConfirmCard => 'Storniraj, povrat radim u SumUpu';

  @override
  String get bonsVoidConfirm => 'Da, storniraj';

  @override
  String get itemsTitle => 'Artikli';

  @override
  String get itemsWithChoice => 'S izborom';

  @override
  String itemsPlusDeposit(String amount) {
    return 'plus $amount povratne naknade';
  }

  @override
  String get itemsColumnItem => 'Artikl';

  @override
  String get itemsPrice => 'Cijena';

  @override
  String get itemsFavorite => 'Favorit';

  @override
  String get itemsInSale => 'U prodaji';

  @override
  String itemsFavoriteRemove(String name) {
    return 'Ukloni $name iz favorita';
  }

  @override
  String itemsFavoriteAdd(String name) {
    return 'Dodaj $name u favorite';
  }

  @override
  String itemsInSaleLabel(String name) {
    return '$name u prodaji';
  }

  @override
  String get itemsChangePrice => 'Promijeni cijenu';

  @override
  String itemsDepositToggle(String amount) {
    return 'Povratna naknada $amount';
  }

  @override
  String get itemsVegan => 'Vegansko';

  @override
  String get itemsSpicy => 'Ljuto';

  @override
  String get itemsTaxRate => 'Porezna stopa';

  @override
  String get itemsChoiceWhenRinging => 'Izbor pri unosu';

  @override
  String itemsChoiceGroups(String groups) {
    return '$groups.';
  }

  @override
  String get itemsWriteFailed => 'Nije uspjelo. Pokušaj ponovno.';

  @override
  String itemsNewPrice(String amount) {
    return 'Nova cijena, dosad $amount';
  }

  @override
  String get itemsApply => 'Primijeni';

  @override
  String get itemsNewItem => 'Novi artikl';

  @override
  String get itemsNewCategory => 'Kategorija';

  @override
  String get itemsEditCategory => 'Uredi kategoriju';

  @override
  String get itemsName => 'Naziv';

  @override
  String get itemsSave => 'Spremi';

  @override
  String get itemsCreate => 'Dodaj';

  @override
  String get itemsNext => 'Dalje';

  @override
  String get itemsChangeName => 'Promijeni naziv';

  @override
  String get itemsCategory => 'Kategorija';

  @override
  String get itemsRemove => 'Ukloni artikl';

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
      one: 'Uklonjen artikl ($count)',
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
  String get categoryTicketTo => 'Listić ide na';

  @override
  String get categoryTicketToHint =>
      'Vrijedi za ovu blagajnu. Može se promijeniti i u postavkama pod Kuhinja.';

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
          'U njoj je još $count artikl. Ukloniti se može tek kad je kategorija prazna.',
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
  String get overviewLast7 => 'Zadnjih 7 dana';

  @override
  String get overviewLast30 => 'Zadnjih 30 dana';

  @override
  String overviewHourRange(int from, int to) {
    return '$from – $to h';
  }

  @override
  String overviewSameAsWeekday(String weekday) {
    return 'Isto kao prošli tjedan ($weekday)';
  }

  @override
  String overviewMoreThanWeekday(int percent, String weekday) {
    return '$percent % više nego prošli tjedan ($weekday)';
  }

  @override
  String overviewLessThanWeekday(int percent, String weekday) {
    return '$percent % manje nego prošli tjedan ($weekday)';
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
  String get overviewNoneInRange => 'U ovom razdoblju još nema računa.';

  @override
  String overviewBarLabel(String label, String amount) {
    return '$label, $amount';
  }

  @override
  String get overviewLoadFailed => 'Brojke se nisu mogle učitati.';

  @override
  String get overviewRetry => 'Pokušaj ponovno';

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
    return '$time h';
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
  String get closeReasonPurchase => 'Nabava';

  @override
  String get closeReasonChange => 'Polog';

  @override
  String get closeReasonOther => 'Ostalo';

  @override
  String get closeCashIn => 'Uplata gotovine';

  @override
  String get closeCashOut => 'Isplata gotovine';

  @override
  String get closeCloseSheet => 'Zatvori';

  @override
  String get closeAmount => 'Iznos';

  @override
  String get closeReason => 'Razlog';

  @override
  String get closeSaveCashIn => 'Spremi uplatu';

  @override
  String get closeSaveCashOut => 'Spremi isplatu';

  @override
  String get closeFloatTitle => 'Polog';

  @override
  String get closeFloatQuestionDrawer =>
      'Koliko je pologa jutros bilo u ladici?';

  @override
  String get closeFloatQuestion => 'Koliko je pologa bilo jutros?';

  @override
  String get closeSaveFloat => 'Spremi polog';

  @override
  String get closeNothingTyped => 'Još ništa nije uneseno';

  @override
  String get closeExact => 'Točno je';

  @override
  String get closeMissing => 'Nedostaje';

  @override
  String get closeTooMuchDrawer => 'Previše u ladici';

  @override
  String get closeTooMuchCash => 'Previše gotovine';

  @override
  String get closeCountDrawer => 'Prebroji ladicu';

  @override
  String get closeCountCash => 'Prebroji gotovinu';

  @override
  String closeStep(int step, int total) {
    return 'Korak $step od $total';
  }

  @override
  String get closeExpectedDrawer => 'Očekivano u ladici';

  @override
  String get closeExpectedCash => 'Očekivano u gotovini';

  @override
  String get closeCounted => 'Izbrojeno';

  @override
  String get closeNext => 'Dalje';

  @override
  String get closeLeaveInDrawer => 'Ostavi u ladici';

  @override
  String get closeFloatForTomorrow => 'Polog za sutra';

  @override
  String get closeDifferenceToExpected => 'Razlika prema očekivanom';

  @override
  String get closeLeaveQuestionDrawer => 'Koliko ostaje u ladici kao polog?';

  @override
  String get closeLeaveQuestion => 'Koliko ostaje kao polog?';

  @override
  String get closeMoreThanCounted =>
      'U ladici ne može ostati više nego što je izbrojeno.';

  @override
  String get closeYouTakeOut => 'Izvadi';

  @override
  String get closeBack => 'Natrag';

  @override
  String get closeCloseDay => 'Zaključi dan';

  @override
  String get closeDayClosed => 'Dan zaključen';

  @override
  String get closeDayIsClosed => 'Dan je zaključen.';

  @override
  String get closeNoOpenDay => 'Nema otvorenog dana.';

  @override
  String get closeNextDayStarts => 'Sljedeći dan počinje prvim računom.';

  @override
  String closeTakenOut(String amount) {
    return 'Izvađeno: $amount';
  }

  @override
  String closeTomorrowDrawer(String amount) {
    return 'Sutra će u ladici biti $amount pologa.';
  }

  @override
  String closeTomorrow(String amount) {
    return 'Sutra će biti $amount pologa.';
  }

  @override
  String closeClosedBy(String name, String time) {
    return 'Zaključio/la $name u $time';
  }

  @override
  String get closePrintReport => 'Ispiši izvještaj';

  @override
  String get closeToKassa => 'Na blagajnu';

  @override
  String get closeReportPrinted => 'Izvještaj ispisan.';

  @override
  String get closeTitle => 'Dnevni zaključak';

  @override
  String get closeDay => 'Dan';

  @override
  String get closeMonth => 'Mjesec';

  @override
  String get closePastDays => 'Prethodni dani';

  @override
  String get closePastDaysNone => 'Još nema zaključenog dana.';

  @override
  String get closePastDaysMore => 'Prikaži starije dane';

  @override
  String get closeClosedPill => 'Zaključeno';

  @override
  String get closeLoadFailed => 'Nije uspjelo. Ponovno otvori ovaj dio.';

  @override
  String get closeDrawer => 'Ladica za novac';

  @override
  String get closeCash => 'Gotovina';

  @override
  String get closeFloatMorning => 'Jutarnji polog';

  @override
  String get closeStillOpen => 'Još otvoreno';

  @override
  String get closeCashTakings => 'Gotovinski primici';

  @override
  String closeDeposited(String reason) {
    return 'Uplaćeno: $reason';
  }

  @override
  String closeWithdrawn(String reason) {
    return 'Isplaćeno: $reason';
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
  String get closeDepositNoVat => 'Povratna naknada, bez PDV-a';

  @override
  String get closeForgotten => 'Zadnji dan još nije zaključen.';

  @override
  String get closeNow => 'Zaključi sada';

  @override
  String get dateMonthShortJanuary => 'Sij';

  @override
  String get dateMonthShortFebruary => 'Velj';

  @override
  String get dateMonthShortMarch => 'Ožu';

  @override
  String get dateMonthShortApril => 'Tra';

  @override
  String get dateMonthShortMay => 'Svi';

  @override
  String get dateMonthShortJune => 'Lip';

  @override
  String get dateMonthShortJuly => 'Srp';

  @override
  String get dateMonthShortAugust => 'Kol';

  @override
  String get dateMonthShortSeptember => 'Ruj';

  @override
  String get dateMonthShortOctober => 'Lis';

  @override
  String get dateMonthShortNovember => 'Stu';

  @override
  String get dateMonthShortDecember => 'Pro';

  @override
  String closeMonthYear(String month, int year) {
    return '$month $year.';
  }

  @override
  String closePeriodSameYear(String from, String to, int year) {
    return 'Od $from do $to $year.';
  }

  @override
  String closePeriodTwoYears(String from, String to) {
    return 'Od $from do $to';
  }

  @override
  String closePeriodDates(String from, String to) {
    return '$from – $to';
  }

  @override
  String get closeMonthlyReport => 'Mjesečni obračun';

  @override
  String get closeReport => 'Obračun';

  @override
  String get closePeriod => 'Razdoblje';

  @override
  String closeFirstMonthlyReport(String date) {
    return 'Prvi mjesečni obračun moguć je od $date.';
  }

  @override
  String closeDayMonth(int day, String month) {
    return '$day. $month';
  }

  @override
  String get closeNoReceiptsInPeriod => 'U ovom razdoblju nema računa.';

  @override
  String get closeRangeHint => 'Dodirni prvi mjesec, zatim zadnji.';

  @override
  String closeMonthAvailableHint(String month, String date) {
    return 'Obračun $month moguć je od $date, kad mjesec završi.';
  }

  @override
  String get closeTestMode => 'Probni rad';

  @override
  String get closePeriodPrinted => 'Obračun ispisan.';

  @override
  String get closeSignatureYear => 'Godišnji račun potpisa';

  @override
  String get closeSignatureMonth => 'Mjesečni račun potpisa';

  @override
  String get closeSignatureComes => 'Dolazi sam s idućim računom.';

  @override
  String closeSignatureCreated(String date, String time, int number) {
    return 'Izrađen $date u $time, račun br. $number';
  }

  @override
  String get closePrint => 'Ispiši';

  @override
  String get closeDays => 'Dani';

  @override
  String get closeMonths => 'Mjeseci';

  @override
  String get closeScreenOnly => 'samo na zaslonu, ne na papiru';

  @override
  String get closeAlsoOnPaper => 'i na papiru';

  @override
  String get closeOneMonth => 'Jedan mjesec';

  @override
  String get closeFromTo => 'Od – do';

  @override
  String get closeYearBefore => 'Prethodna godina';

  @override
  String get closeYearAfter => 'Sljedeća godina';

  @override
  String get closeNoPrinter => 'Nije postavljen pisač.';

  @override
  String get settingsTitle => 'Postavke';

  @override
  String settingsRegisterAt(String business) {
    return 'Kassa 1 · $business';
  }

  @override
  String get settingsDevices => 'Uređaji na ovoj blagajni';

  @override
  String get settingsDrawer => 'Ladica za novac';

  @override
  String get settingsDrawerHelp => 'Isključi ako nema ladice za novac.';

  @override
  String get settingsDeviceTest => 'Testiraj uređaje';

  @override
  String get settingsDeviceTestHelp => 'Probni ispis, otvaranje ladice.';

  @override
  String get settingsDisplay => 'Prikaz';

  @override
  String get settingsImages => 'Artikli sa slikama';

  @override
  String get settingsImagesHelp => 'Velike tipke s fotografijom.';

  @override
  String get settingsView => 'Izgled';

  @override
  String get settingsViewHelp =>
      'Tamno je ugodnije navečer i u tamnim prostorijama.';

  @override
  String get settingsThemeSystem => 'Kao tablet';

  @override
  String get settingsThemeLight => 'Svijetlo';

  @override
  String get settingsThemeDark => 'Tamno';

  @override
  String get settingsRegister => 'Blagajna';

  @override
  String get settingsVoidChef => 'Storno samo šef';

  @override
  String get settingsVoidChefHelp =>
      'Djelatnici tada ne mogu stornirati račune.';

  @override
  String get settingsPayments => 'Plaćanje';

  @override
  String get settingsSplitPayment => 'Dio gotovinom, ostatak karticom';

  @override
  String get settingsCardTip => 'Napojnica pri plaćanju karticom';

  @override
  String get settingsDiscount => 'Popust';

  @override
  String get settingsOpenAmount => 'Slobodan iznos';

  @override
  String get settingsAccessOff => 'Nitko';

  @override
  String get settingsAccessAll => 'Svi';

  @override
  String get settingsAccessChef => 'Samo šef';

  @override
  String get settingsKind => 'Vrsta blagajne';

  @override
  String get settingsKindImbiss => 'Zalogajnica';

  @override
  String get settingsKindImbissHelp => 'Unesi i odmah naplati';

  @override
  String get settingsKindRestaurant => 'Restoran';

  @override
  String get settingsKindRestaurantHelp => 'Stolovi i otvorene narudžbe';

  @override
  String settingsKindBlocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count narudžbi je otvoreno. Prvo ih naplati ili storniraj.',
      few: '$count narudžbe su otvorene. Prvo ih naplati ili storniraj.',
      one: '$count narudžba je otvorena. Prvo je naplati ili storniraj.',
    );
    return '$_temp0';
  }

  @override
  String get settingsKindPlanLocked =>
      'Restoran je zaseban paket. Pitaj svog pružatelja usluge.';

  @override
  String settingsKindPlanPending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Tvoj paket je Zalogajnica. Blagajna prelazi na način Zalogajnica čim $count otvorenih narudžbi bude naplaćeno ili stornirano.',
      few:
          'Tvoj paket je Zalogajnica. Blagajna prelazi na način Zalogajnica čim $count otvorene narudžbe budu naplaćene ili stornirane.',
      one:
          'Tvoj paket je Zalogajnica. Blagajna prelazi na način Zalogajnica čim $count otvorena narudžba bude naplaćena ili stornirana.',
    );
    return '$_temp0';
  }

  @override
  String get settingsKindPlanRestaurant =>
      'Tvoj paket je Restoran. Pojedinu blagajnu možeš prebaciti na način Zalogajnica, npr. na pultu za preuzimanje.';

  @override
  String get settingsTables => 'Stolovi';

  @override
  String get settingsTableCount => 'Broj stolova';

  @override
  String get settingsOrderCancel => 'Storno naručenog';

  @override
  String get settingsDepositReturn => 'Povrat ambalaže';

  @override
  String get settingsVoucher => 'Vaučer';

  @override
  String get settingsVoucherInfo => 'Prodaja i unovčavanje vaučera';

  @override
  String get settingsInvoice => 'Račun za tvrtku';

  @override
  String get settingsInvoiceInfo => 'Ispiši račun s imenom i adresom kupca';

  @override
  String get settingsReceiptTitle => 'Račun za kupca';

  @override
  String get settingsReceiptAlways => 'Uvijek ispiši';

  @override
  String get settingsReceiptAlwaysInfo => 'Nakon svake prodaje, kao dosad';

  @override
  String get settingsReceiptBoth => 'Ispis i digitalno';

  @override
  String get settingsReceiptBothInfo => 'Ispiši i dodatno prikaži QR kod';

  @override
  String get settingsReceiptDigital => 'Digitalno, ispis na zahtjev';

  @override
  String get settingsReceiptDigitalInfo =>
      'Prikaži QR kod, ispis samo na dodir';

  @override
  String get settingsReceiptNeedsServer =>
      'Radi samo kad je Kassa povezana s poslužiteljem.';

  @override
  String get settingsReceiptQrHint =>
      'Kupac mora moći vidjeti QR kod na zaslonu.';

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
    return 'Stol $number';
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
  String get settingsKitchenMode => 'Kuhinjski listić';

  @override
  String get settingsKitchenOff => 'Isključeno';

  @override
  String get settingsKitchenAtReceiptPrinter => 'Na pisaču računa';

  @override
  String get settingsKitchenAtKitchenPrinter => 'Na kuhinjskom pisaču';

  @override
  String get settingsKitchenLanguage => 'Jezik kuhinjskog listića';

  @override
  String get settingsKitchenNoPrinter =>
      'Nije postavljen kuhinjski pisač. Kuhinjski listić se neće ispisati.';

  @override
  String get settingsKitchenCategories => 'Kategorije za kuhinju';

  @override
  String get settingsKitchenCategoryOn => 'idu na kuhinjski listić';

  @override
  String get settingsKitchenCategoryOff => 'ne idu na kuhinjski listić';

  @override
  String get settingsKitchenPreview => 'Pretpregled';

  @override
  String get settingsKitchenSample => 'Probni ispis';

  @override
  String get settingsKitchenSamplePrinting => 'Ispisuje …';

  @override
  String get settingsKitchenSamplePrinted => 'Probni listić ispisan.';

  @override
  String get kassaKitchenNotPrinted => 'Kuhinjski listić nije ispisan';

  @override
  String get kassaKitchenPrint => 'Ispiši kuhinjski listić';

  @override
  String get kassaKitchenPrinting => 'Kuhinjski listić se ispisuje …';

  @override
  String get kassaKitchenPrinted => 'Kuhinjski listić ispisan.';

  @override
  String get bonsKitchenNothing => 'Na ovom računu nema ničega za kuhinju.';

  @override
  String get settingsKitchenNoReceiptPrinter =>
      'Nije postavljen pisač računa. Kuhinjski listić se neće ispisati.';

  @override
  String kassaKitchenLateMore(int count) {
    return 'Još neispisanih kuhinjskih listića: $count';
  }

  @override
  String get kassaKitchenDismiss => 'Sakrij';

  @override
  String get tipGuestPays => 'Gost plaća';

  @override
  String get tipTip => 'Napojnica';

  @override
  String get tipNone => 'Bez napojnice';

  @override
  String tipToTerminal(String amount) {
    return 'Na terminal $amount';
  }

  @override
  String tipConfirm(String amount) {
    return 'Napojnica $amount?';
  }

  @override
  String get tipConfirmYes => 'Da, točno';

  @override
  String get tipConfirmNo => 'Promijeni';

  @override
  String get tipTooLow => 'Iznos je manji od ukupnog.';

  @override
  String kassaTipDone(String amount) {
    return 'od toga napojnica $amount';
  }

  @override
  String unclearTip(String amount) {
    return 'Od toga napojnica $amount';
  }

  @override
  String get closeReasonTip => 'Napojnica';

  @override
  String get splitWhole => 'Cijeli iznos';

  @override
  String get splitPart => 'Dio gotovinom';

  @override
  String get splitCashPart => 'Gotovinski dio';

  @override
  String get splitRest => 'Ostatak karticom';

  @override
  String splitGo(String amount) {
    return 'Dalje na karticu $amount';
  }

  @override
  String get splitNeedCash => 'Unesi gotovinski dio.';

  @override
  String splitRestTooSmall(String amount) {
    return 'Ostatak karticom najmanje $amount.';
  }

  @override
  String splitCardFailed(String amount) {
    return 'Kartica nije naplaćena. Vrati $amount u gotovini ili pokušaj ponovno.';
  }

  @override
  String kassaCashPartDone(String amount) {
    return 'Gotovinski dio $amount';
  }

  @override
  String unclearCashPart(String amount) {
    return 'Gotovinski dio od $amount već je naplaćen.';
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
    return 'Vrati $amount u SumUpu.';
  }

  @override
  String bonsVoidCardBackTip(String amount, String tip) {
    return 'Vrati $amount u SumUpu, od toga $tip napojnice.';
  }

  @override
  String bonsVoidCashIn(String amount) {
    return 'Dobivaš natrag $amount u gotovini.';
  }

  @override
  String bonsVoidVoucherBack(String code, String amount) {
    return 'Vaučeru $code vraća se $amount.';
  }

  @override
  String bonsVoidVoucherSold(String code) {
    return 'Vaučer $code nakon toga više ne vrijedi. Uzmi vaučer natrag od kupca.';
  }

  @override
  String get discountTitle => 'Popust';

  @override
  String discountOn(String what) {
    return 'Popust na: $what';
  }

  @override
  String get discountWholeReceipt => 'cijeli račun';

  @override
  String get discountReason => 'Razlog';

  @override
  String get discountReasonRegular => 'Stalni gost';

  @override
  String get discountReasonStaff => 'Djelatnik';

  @override
  String get discountReasonComplaint => 'Reklamacija';

  @override
  String get discountReasonPromotion => 'Akcija';

  @override
  String get discountReasonInvitation => 'Na račun kuće';

  @override
  String get discountHeight => 'Visina';

  @override
  String get discountAmount => 'Iznos';

  @override
  String get discountNew => 'Novo';

  @override
  String get discountRemove => 'Ukloni';

  @override
  String get discountApply => 'Primijeni';

  @override
  String get discountLineHint =>
      'Za pojedinu stavku dodirni tu stavku na računu.';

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
  String get openAmountTax => 'Porezna stopa';

  @override
  String get openAmountAdd => 'Dodaj na račun';

  @override
  String get openAmountNeedTax => 'Odaberi poreznu stopu';

  @override
  String openAmountLine(int percent) {
    return 'Razno $percent %';
  }

  @override
  String get closeDiscounts => 'Popusti';

  @override
  String get closeCardTip => 'Napojnice karticom';

  @override
  String get closeCardAccount => 'Na kartični račun';

  @override
  String get bonsSubtotal => 'Međuzbroj';

  @override
  String get bonsTipIncluded => 'od toga napojnica';

  @override
  String get kassaMore => 'Više';

  @override
  String get kassaDepositReturn => 'Povrat ambalaže';

  @override
  String get depositReturnTotal => 'Povrat';

  @override
  String get depositReturnAdd => 'Dodaj na račun';

  @override
  String kassaPayOut(String amount) {
    return 'Isplati $amount';
  }

  @override
  String get kassaDepositReturnDenied =>
      'Povrat ambalaže za tebe nije omogućen.';

  @override
  String get kassaPayOutDone => 'Isplati';

  @override
  String get kassaVoucher => 'Vaučer';

  @override
  String get voucherSell => 'Prodaj';

  @override
  String get voucherCheck => 'Provjeri';

  @override
  String get voucherOther => 'Drugi iznos';

  @override
  String get voucherAdd => 'Dodaj na račun';

  @override
  String voucherRange(String min, String max) {
    return 'Od $min do $max';
  }

  @override
  String get voucherNotWithRedeem => 'Ovaj se račun plaća vaučerom.';

  @override
  String get voucherCode => 'Kod';

  @override
  String get voucherValue => 'Vrijednost';

  @override
  String get voucherBalance => 'Stanje';

  @override
  String get voucherUnknown => 'Blagajna ne poznaje ovaj vaučer.';

  @override
  String get voucherReadFailed => 'Nije uspjelo. Pokušaj ponovno.';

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
  String get voucherMoveSale => 'Prodan';

  @override
  String get voucherMoveRedeem => 'Unovčen';

  @override
  String get voucherMoveVoidSale => 'Prodaja stornirana';

  @override
  String get voucherMoveVoidRedeem => 'Unovčenje stornirano';

  @override
  String get voucherMoveOther => 'Drugo knjiženje';

  @override
  String get voucherPrint => 'Ispiši vaučer';

  @override
  String get bonsVoidVoucherRedeemed =>
      'Vaučer je već unovčen. Ovaj se račun ne može stornirati.';

  @override
  String get bonsVoucherPrinted => 'Vaučer ispisan';

  @override
  String get kassaPayVoucher => 'Vaučer';

  @override
  String get voucherRedeemTitle => 'Unovči vaučer';

  @override
  String get voucherDue => 'Za plaćanje';

  @override
  String get voucherUse => 'Unovčuje se';

  @override
  String get voucherLeft => 'Ostaje na vaučeru';

  @override
  String voucherRedeemAll(String amount) {
    return 'Unovči $amount';
  }

  @override
  String voucherRedeemPart(String amount, String rest) {
    return 'Unovči $amount, ostatak $rest';
  }

  @override
  String get voucherEmpty => 'Ovaj je vaučer potrošen.';

  @override
  String get voucherVoided => 'Ovaj je vaučer storniran.';

  @override
  String get voucherTestOnly => 'Ovo je probni vaučer.';

  @override
  String get voucherLiveOnly => 'Ovaj vaučer ne vrijedi u probnom načinu.';

  @override
  String get voucherAlreadyOnReceipt => 'Ovaj je vaučer već na računu.';

  @override
  String get kassaDue => 'Još za plaćanje';

  @override
  String get kassaFinishVoucher => 'Završi s vaučerom';

  @override
  String get kassaPaidByVoucher => 'Plaćeno vaučerom';

  @override
  String get voucherChanged => 'Stanje se promijenilo. Provjeri ponovno.';

  @override
  String unclearVoucherPart(String amount) {
    return 'Vaučerom $amount';
  }

  @override
  String voucherWithCode(String code) {
    return 'Vaučer $code';
  }

  @override
  String get invoiceButton => 'Račun za tvrtku';

  @override
  String get invoiceRecipient => 'Račun za';

  @override
  String get invoicePrint => 'Ispiši račun za tvrtku';

  @override
  String get invoiceChange => 'Promijeni';

  @override
  String get invoicePrinted => 'Račun za tvrtku ispisan.';

  @override
  String get invoiceHint400 => 'Iznad 400 €: račun treba ime i adresu kupca.';

  @override
  String get customerPickerTitle => 'Odaberi poslovnog kupca';

  @override
  String get customerAll => 'Svi';

  @override
  String get customerNew => 'Novi kupac';

  @override
  String get customerEmpty => 'Još nema spremljenih poslovnih kupaca.';

  @override
  String get customerFormTitle => 'Primatelj računa';

  @override
  String get customerName => 'Naziv tvrtke';

  @override
  String get customerAddress1 => 'Ulica i kućni broj';

  @override
  String get customerAddress2 => 'Poštanski broj i mjesto';

  @override
  String get customerVatId => 'PDV ID (ako postoji)';

  @override
  String get customerKeep => 'Spremi kao poslovnog kupca';

  @override
  String get customerSave => 'Primijeni';

  @override
  String get customerCancel => 'Odustani';

  @override
  String get customerSaveFailed => 'Nije uspjelo. Pokušaj ponovno.';

  @override
  String get customerNameMissing => 'Unesi naziv.';

  @override
  String get customerAddressMissing => 'Unesi adresu.';

  @override
  String get customerVatIdMissing => 'Iznad 10.000 € račun treba PDV ID kupca.';

  @override
  String get customerTooLong => 'Tekst je predug.';

  @override
  String get kassaReceiptQrCaption => 'Ponesite račun na mobitelu';

  @override
  String get kassaPrintReceiptNow => 'Ispiši račun';

  @override
  String get kassaReceiptOfflinePrinted => 'Nema interneta, račun se ispisuje.';

  @override
  String get kassaReceiptOfflineLater =>
      'Nema interneta: digitalni račun bit će dostupan kasnije.';

  @override
  String get bonsDeliveryTitle => 'Račun';

  @override
  String get bonsDeliveryPrinted => 'Ispisan';

  @override
  String get bonsDeliveryDigital => 'Ponuđen digitalno';

  @override
  String get closeVoucherPaid => 'Plaćeno vaučerom';

  @override
  String get closeVoucherSold => 'Prodani vaučeri';

  @override
  String get closeDepositReturn => 'Povrat ambalaže';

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
  String get tablesNewCounterOrder => 'Nova narudžba na pultu';

  @override
  String tablesTable(int number) {
    return 'Stol $number';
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
  String get tablesNotOrdered => 'Nije poslano';

  @override
  String get tablesKitchenMissing => 'Nedostaje kuhinjski listić';

  @override
  String tablesHandheldReceiptMissing(int number, String name) {
    return 'Račun $number s ručnog uređaja ($name) nije ispisan.';
  }

  @override
  String tablesHandheldReceiptMissingPlain(int number) {
    return 'Račun $number s ručnog uređaja nije ispisan.';
  }

  @override
  String get tablesInterim => 'Međuračun';

  @override
  String get tablesCardPending => 'Kartica u tijeku';

  @override
  String get tablesBackToTables => 'Stolovi';

  @override
  String get closeOrders => 'Narudžbe';

  @override
  String get closeOpenOrders => 'Otvorene narudžbe';

  @override
  String closeOpenOrdersHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count narudžbi ostaje otvoreno i sutra će opet biti tu.',
      few: '$count narudžbe ostaju otvorene i sutra će opet biti tu.',
      one: '$count narudžba ostaje otvorena i sutra će opet biti tu.',
    );
    return '$_temp0';
  }

  @override
  String get closeCancelledBefore => 'Stornirano prije računa';

  @override
  String get orderOrdered => 'Naručeno';

  @override
  String get orderNew => 'Novo';

  @override
  String orderRound(int round, String time) {
    return 'Runda $round, $time';
  }

  @override
  String get orderPlace => 'Naruči';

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
    return 'Kuhinjski listić za $name nije ispisan. Provjeri u kuhinji.';
  }

  @override
  String get orderKitchenPrint => 'Ispiši';

  @override
  String get orderRoundReprint => 'Kuhinjski listić ponovno';

  @override
  String get orderReasonWrongEntry => 'Pogrešno uneseno';

  @override
  String get orderReasonGuestDeclined => 'Gost više ne želi';

  @override
  String get orderReasonSoldOut => 'Rasprodano';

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
    return '$_temp0 To se ne može poništiti.';
  }

  @override
  String orderCancelAllNew(int count, String lines) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Uz to otpada $count stavki pod Novo: $lines.',
      few: 'Uz to otpadaju $count stavke pod Novo: $lines.',
      one: 'Uz to otpada $count stavka pod Novo: $lines.',
    );
    return '$_temp0';
  }

  @override
  String get orderCancelAllConfirm => 'Storniraj sve';

  @override
  String get orderCancelBack => 'Natrag';

  @override
  String get orderCancelChefOnly => 'Naručeno stornira samo šef.';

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
  String get orderSplitBack => 'Natrag';

  @override
  String get orderSplitTableEmpty => 'Sve je na ovom računu.';

  @override
  String get orderSplitBillEmpty =>
      'Dodirni komad na stolu da ga premjestiš ovamo.';

  @override
  String orderSplitRow(
    int quantity,
    String details,
    String amount,
    String column,
    String target,
  ) {
    return '$quantity puta $details, $amount eura, $column, dodir premješta u: $target';
  }

  @override
  String get orderPayBack => 'Natrag';

  @override
  String get orderPayNextBill => 'Sljedeći račun';

  @override
  String get orderPayDone => 'Gotovo';

  @override
  String get orderPayChanged => 'Ova se narudžba promijenila. Odaberi ponovno.';

  @override
  String unclearOrderUnreadable(String name) {
    return 'Račun se više ne može složiti. Odaberi Ne: $name ostaje otvoren i može se ponovno naplatiti. Ako je novac stigao na SumUp, prvo ga vrati u aplikaciji SumUp.';
  }

  @override
  String unclearOrderEffectPaidPrint(String name) {
    return 'Blagajna bilježi račun kao plaćanje karticom i ispisuje ga. Komadi za $name tada su plaćeni.';
  }

  @override
  String unclearOrderEffectPaid(String name) {
    return 'Blagajna bilježi račun kao plaćanje karticom. Komadi za $name tada su plaćeni.';
  }

  @override
  String unclearOrderEffectOpen(String name) {
    return 'Blagajna odbacuje plaćanje. $name ostaje otvoren i može se ponovno naplatiti; trenutačni račun ostaje kakav jest.';
  }

  @override
  String get orderInterim => 'Međuračun';

  @override
  String get orderMoveTable => 'Promijeni stol';

  @override
  String get orderOrderFirst => 'Prvo naruči.';

  @override
  String get orderNothingOpen => 'Ništa nije otvoreno.';

  @override
  String get orderInterimPrinting => 'Međuračun se ispisuje …';

  @override
  String get orderInterimPrinted => 'Međuračun ispisan.';

  @override
  String get orderInterimNotRecorded =>
      'Međuračun je ispisan, ali nije zabilježen u dnevniku.';

  @override
  String get orderInterimFailed => 'Međuračun nije uspio. Pokušaj ponovno.';

  @override
  String get orderMoveNoFreeTable => 'Nema slobodnog stola.';

  @override
  String get bonsTabReceipts => 'Računi';

  @override
  String get bonsTabOrders => 'Narudžbe';

  @override
  String get bonsOrderOpen => 'otvorena';

  @override
  String get bonsOrderPaid => 'plaćena';

  @override
  String get bonsOrderCancelled => 'stornirana';

  @override
  String get bonsOrdersNone => 'Danas još nema narudžbi.';

  @override
  String get bonsOrderNothingSelected =>
      'Dodirni narudžbu da vidiš njezin dnevnik.';

  @override
  String get bonsLogOpened => 'Otvorena';

  @override
  String bonsLogRound(int round, String lines) {
    return 'Runda $round: $lines';
  }

  @override
  String bonsLogCancelled(String lines, String reason) {
    return 'Stornirano: $lines, $reason';
  }

  @override
  String bonsLogInterim(String amount) {
    return 'Međuračun $amount';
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
  String get bonsLogReopened => 'Ponovno otvorena';

  @override
  String get bonsLogClosed => 'Završena';

  @override
  String get bonsLogOther => 'Drugi unos';

  @override
  String get bonsLogBack => 'Natrag na dnevnik';

  @override
  String bonsVoidReopensAt(String name) {
    return 'Stavke će zatim ponovno biti otvorene za $name.';
  }

  @override
  String get bonsVoidReopensCounter =>
      'Stavke će zatim ponovno biti otvorene kao narudžba na pultu.';

  @override
  String get kitchenStationBar => 'BAR';

  @override
  String get kitchenStationSchank => 'ŠANK';

  @override
  String get kitchenStationGrill => 'ROŠTILJ';

  @override
  String get kitchenStationPizza => 'PIZZA';

  @override
  String get kitchenStationSushi => 'SUSHI';

  @override
  String get kitchenStationCold => 'HLADNA KUHINJA';

  @override
  String get kitchenStationDessert => 'DESERT';

  @override
  String get kitchenStationKitchen2 => 'KUHINJA 2';

  @override
  String kitchenCourseHold(int number) {
    return '$number. SLIJED: ČEKAJ';
  }

  @override
  String get kitchenCall => 'KRENI';

  @override
  String kitchenCourse(int number) {
    return '$number. slijed';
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
  String get stationPizza => 'Pizza';

  @override
  String get stationSushi => 'Sushi';

  @override
  String get stationCold => 'Hladna kuhinja';

  @override
  String get stationDessert => 'Desert';

  @override
  String get stationKitchen2 => 'Kuhinja 2';

  @override
  String stationSlipMissing(String station) {
    return 'Nedostaje kuhinjski listić: $station';
  }

  @override
  String stationNotPrinted(String stations) {
    return 'Kuhinjski listić nije ispisan: $stations';
  }

  @override
  String stationSlipMissingHint(String name, String station) {
    return 'Kuhinjski listić za $name nije ispisan. Provjeri na stanici $station.';
  }

  @override
  String get stationAdd => 'Dodaj stanicu';

  @override
  String get stationSheetTitle => 'Stanica';

  @override
  String get stationPrints => 'Ispisuje';

  @override
  String get stationOwnPrinter => 'Vlastiti pisač';

  @override
  String get stationNoPrinter =>
      'Nije postavljen pisač. Ova stanica neće ispisivati kuhinjske listiće.';

  @override
  String get stationRemove => 'Ukloni stanicu';

  @override
  String stationRemoveQuestion(String name) {
    return 'Ukloniti stanicu $name? Njezine kategorije tada se vraćaju kuhinji. Kuhinjski listići ove stanice koji još nedostaju bit će skriveni.';
  }

  @override
  String get stationRemoveConfirm => 'Ukloni';

  @override
  String get stationRemoveBack => 'Natrag';

  @override
  String stationRemoveBlocked(int count) {
    return 'To je moguće tek kad nijedna narudžba nije otvorena. Otvoreno: $count.';
  }

  @override
  String get stationNone => 'Bez listića';

  @override
  String get stationCategories => 'Stanica po kategoriji';

  @override
  String get courseSetting => 'Sljedovi';

  @override
  String get courseSettingHelp =>
      'Naruči predjelo i glavno jelo zajedno. Kuhinja čeka dok ne pozoveš slijed.';

  @override
  String courseBlocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count narudžbi još ima slijed koji čeka. Prvo ga pozovi.',
      few: '$count narudžbe još imaju slijed koji čeka. Prvo ga pozovi.',
      one: '$count narudžba još ima slijed koji čeka. Prvo ga pozovi.',
    );
    return '$_temp0';
  }

  @override
  String get courseNext => 'Sljedeći slijed';

  @override
  String courseNumber(int n) {
    return '$n. slijed';
  }

  @override
  String courseWaitingMark(int n) {
    return 'čeka · $n. slijed';
  }

  @override
  String get courseRemove => 'Ukloni crtu razdvajanja';

  @override
  String courseCall(int n) {
    return 'Pozovi $n. slijed';
  }

  @override
  String courseWaiting(int n) {
    return '$n. slijed čeka';
  }

  @override
  String courseCalledLog(int n) {
    return '$n. slijed pozvan';
  }

  @override
  String get courseCallFailed => 'Poziv nije spremljen. Pokušaj ponovno.';

  @override
  String get soldOutToday => 'Danas rasprodano';

  @override
  String get soldOutBack => 'Opet ima';

  @override
  String get soldOutLabel => 'Rasprodano';

  @override
  String get soldOutLockToday => 'Blokiraj za danas';

  @override
  String soldOutCloseHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count artikala je danas rasprodano i sutra će opet biti dostupno.',
      few: '$count artikla su danas rasprodana i sutra će opet biti dostupna.',
      one: '$count artikl je danas rasprodan i sutra će opet biti dostupan.',
    );
    return '$_temp0';
  }

  @override
  String get soldOutLockFailed => 'Stornirano. Artikl nije blokiran.';

  @override
  String openOrdersNotice(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count narudžbi je otvoreno',
      few: '$count narudžbe su otvorene',
      one: '$count narudžba je otvorena',
    );
    return '$_temp0';
  }

  @override
  String get openOrdersOpen => 'Otvori';

  @override
  String get openOrdersBack => 'Natrag na blagajnu';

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
  String get roomFirstTable => 'Prvi stol';

  @override
  String get roomCount => 'Broj';

  @override
  String roomRange(int first, int last) {
    return 'Stolovi $first – $last';
  }

  @override
  String roomRangeOne(int number) {
    return 'Stol $number';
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
  String get roomRemoveBack => 'Natrag';

  @override
  String roomRemoveBlocked(int count) {
    return 'To je moguće tek kad u ovoj prostoriji nijedna narudžba nije otvorena. Otvoreno: $count.';
  }

  @override
  String get roomTablesHint => 'Stolovi se postavljaju u prostorijama.';

  @override
  String get roomNameLokal => 'Lokal';

  @override
  String get roomNameGastgarten => 'Vrt';

  @override
  String get roomNameTerrasse => 'Terasa';

  @override
  String get roomNameBar => 'Bar';

  @override
  String get roomNameSaal => 'Dvorana';

  @override
  String get roomNameStueberl => 'Sobica';

  @override
  String get roomNameWintergarten => 'Zimski vrt';

  @override
  String get roomNameOben => 'Gore';

  @override
  String get roomNameKeller => 'Podrum';

  @override
  String get roomNameNebenraum => 'Separe';

  @override
  String roomTabBusy(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count stolova zauzeto',
      few: '$count stola zauzeta',
      one: '$count stol zauzet',
    );
    return '$name, $_temp0';
  }

  @override
  String get planArrange => 'Rasporedi';

  @override
  String get planArrangeDone => 'Gotovo';

  @override
  String get planArrangeHint => 'Dodirni stol, zatim njegovo mjesto.';

  @override
  String get planNoSpace => 'Ovdje nema mjesta.';

  @override
  String get planShapeSquare => 'Kvadrat';

  @override
  String get planShapeRound => 'Krug';

  @override
  String get planShapeWide => 'Vodoravno';

  @override
  String get planShapeTall => 'Okomito';

  @override
  String get planTakeOut => 'Makni iz plana';

  @override
  String get planSelected => 'odabran';

  @override
  String planCell(int column, int row) {
    return 'Stupac $column, red $row';
  }

  @override
  String get allergenRowLabel => 'Alergeni';

  @override
  String get allergenNotRecorded => 'Nije uneseno';

  @override
  String get allergenNone => 'Nema';

  @override
  String get allergenSave => 'Spremi';

  @override
  String get allergenSaveNone => 'Spremi: bez alergena';

  @override
  String get allergenReset => 'Vrati na „Nije uneseno“';

  @override
  String get allergenResetQuestion =>
      'Izbrisati unesene alergene? Artikl će tada opet biti na „Nije uneseno“.';

  @override
  String get allergenResetBack => 'Natrag';

  @override
  String get allergenResetConfirm => 'Izbriši';

  @override
  String get allergenBack => 'Natrag';

  @override
  String get allergenNameA => 'Žitarice s glutenom';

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
  String get allergenNameG => 'Mlijeko ili laktoza';

  @override
  String get allergenNameH => 'Orašasti plodovi';

  @override
  String get allergenNameL => 'Celer';

  @override
  String get allergenNameM => 'Gorušica';

  @override
  String get allergenNameN => 'Sezam';

  @override
  String get allergenNameO => 'Sulfiti';

  @override
  String get allergenNameP => 'Lupina';

  @override
  String get allergenNameR => 'Mekušci';

  @override
  String get allergenPrint => 'Ispiši popis alergena';

  @override
  String get allergenPrinted => 'Popis alergena ispisan.';

  @override
  String get allergenSoldOutNone =>
      'Nijedan od 14 glavnih alergena (prema jelovniku)';

  @override
  String get allergenSoldOutUnknown => 'Alergeni nisu uneseni';

  @override
  String get stationPrinterSearch => 'Traži pisače';

  @override
  String get handOverTable => 'Predaj stol';

  @override
  String get handOverCounter => 'Predaj narudžbu';

  @override
  String get handOverLocked => 'Plaćanje karticom otvoreno.';

  @override
  String get handOverChef => 'Prava šefa';

  @override
  String handOverDone(String name, String to) {
    return '$name sada vodi $to.';
  }

  @override
  String get handOverFailed => 'Nije uspjelo. Pogledaj ponovno.';

  @override
  String orderLogHandedOver(String from, String to) {
    return 'Predano: $from → $to';
  }

  @override
  String get staffCardTitle => 'Djelatnici';

  @override
  String get staffCardAccess => 'Tko smije otvoriti zauzet stol?';

  @override
  String get staffCardAccessOwn => 'Samo zaduženi';

  @override
  String get staffCardLogout => 'Odjava nakon svake narudžbe';

  @override
  String get staffCardLogoutHelp =>
      'Nakon narudžbe i nakon naplate blagajna ponovno traži PIN.';

  @override
  String get staffCardTipPayout => 'Napojnica karticom isplaćuje se u gotovini';

  @override
  String get staffCardTipPayoutHelp =>
      'Obračun je tada oduzima od „Gotovina za predaju“.';

  @override
  String tablesNotYours(String name, String owner) {
    return '$name vodi $owner.';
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
  String get settlementCardTip => 'Napojnica karticom';

  @override
  String get settlementOpen => 'Još otvoreno';

  @override
  String settlementOpenTables(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count stolova',
      few: '$count stola',
      one: '$count stol',
    );
    return '$_temp0';
  }

  @override
  String get settlementHandOverAll => 'Predaj sve';

  @override
  String get settlementPrinted => 'Obračun ispisan.';

  @override
  String get settlementCashDue => 'Gotovina za predaju';

  @override
  String settlementTipOwed(String amount) {
    return 'Dobivaš još $amount napojnice.';
  }

  @override
  String settlementTipOwedFor(String name, String amount) {
    return '$name dobiva još $amount napojnice.';
  }

  @override
  String get settlementStaffToday => 'Djelatnici danas';

  @override
  String handOverAllDone(int count, String to) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count stolova',
      few: '$count stola',
      one: '$count stol',
    );
    return '$_temp0 sada vodi $to.';
  }

  @override
  String handOverAllSkipped(int n) {
    return 'Nije predano: $n (plaćanje karticom otvoreno).';
  }

  @override
  String get setupHandheld => 'Poveži kao ručni uređaj';

  @override
  String get setupHandheldHint => 'S kodom s blagajne';

  @override
  String get handheldScanHint =>
      'Skeniraj kod na blagajni: Postavke, Ručni uređaji, Poveži ručni uređaj.';

  @override
  String get handheldBack => 'Natrag';

  @override
  String get handheldConnecting => 'Povezivanje …';

  @override
  String handheldPaired(String name, int number) {
    return 'Povezano: $name. Ovaj uređaj je ručni uređaj $number.';
  }

  @override
  String get handheldUnreachable =>
      'Blagajna nije dostupna u ovoj Wi-Fi mreži.';

  @override
  String get handheldCodeExpired =>
      'Kod više ne vrijedi. Prikaži novi kod na blagajni.';

  @override
  String handheldNeedsVersion(String version) {
    return 'Ovaj ručni uređaj treba verziju $version.';
  }

  @override
  String get handheldCameraDenied => 'Kassa ne smije koristiti kameru.';

  @override
  String get handheldCameraRetry => 'Pokušaj ponovno';

  @override
  String get handheldScanAgain => 'Skeniraj ponovno';

  @override
  String handheldNumber(int number) {
    return 'Ručni uređaj $number';
  }

  @override
  String linkOnline(String name) {
    return 'Povezano: $name';
  }

  @override
  String get linkConnecting => 'Povezivanje …';

  @override
  String get linkOffline => 'Nema veze s blagajnom';

  @override
  String get handheldCardTitle => 'Ručni uređaji';

  @override
  String get handheldCardHelp =>
      'Konobari naručuju za stolom mobitelom. Blagajna mora ostati uključena.';

  @override
  String get handheldCardPair => 'Poveži ručni uređaj';

  @override
  String get handheldCardConnected => 'povezan';

  @override
  String handheldCardLastSeen(String time) {
    return 'zadnji put viđen u $time';
  }

  @override
  String get handheldCardNeverSeen => 'nije povezan';

  @override
  String get handheldCardListenError =>
      'Blagajna ne može primati veze u Wi-Fi mreži. Ručni uređaji se trenutačno ne mogu povezati.';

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
  String get handheldPairValid => 'Kod vrijedi pet minuta i za jedan uređaj.';

  @override
  String get handheldPairClose => 'Zatvori';

  @override
  String get handheldPairNoWifi =>
      'Blagajna nije spojena ni na jednu Wi-Fi mrežu.';

  @override
  String get handheldPairExpired => 'Kod je istekao.';

  @override
  String get handheldPairNewCode => 'Novi kod';

  @override
  String get handheldPairFailed => 'Kod se nije mogao izraditi.';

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
  String get handheldLogout => 'Odjava';

  @override
  String get handheldCounterNew => 'Narudžba na pultu';

  @override
  String handheldSlipMissing(String name) {
    return 'Nedostaje kuhinjski listić: $name';
  }

  @override
  String handheldNewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count artikala pod Novo',
      few: '$count artikla pod Novo',
      one: '$count artikl pod Novo',
    );
    return '$_temp0';
  }

  @override
  String get handheldTabMenu => 'Jelovnik';

  @override
  String handheldTabOrdered(int count) {
    return 'Naručeno ($count)';
  }

  @override
  String get handheldSending => 'Šalje se …';

  @override
  String handheldPlaced(String name) {
    return '$name: naručeno.';
  }

  @override
  String get handheldRefusedMenuChanged =>
      'Jelovnik se promijenio. Provjeri i ponovno naruči.';

  @override
  String handheldRefusedSoldOut(String names) {
    return 'Rasprodano: $names.';
  }

  @override
  String handheldRefusedNotOnMenu(String names) {
    return 'Više nije na jelovniku: $names.';
  }

  @override
  String handheldRefusedLocked(String name) {
    return 'U tijeku je plaćanje karticom: $name.';
  }

  @override
  String get handheldRefusedChanged => 'Stol se promijenio.';

  @override
  String get handheldRefusedFailed =>
      'Blagajna to nije mogla spremiti. Pokušaj ponovno.';

  @override
  String get handheldRefusedNotAllowed => 'To nije dopušteno.';

  @override
  String get handheldRefusedNoPrinter =>
      'Na blagajni nije postavljen pisač računa.';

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
      'Nema odgovora od blagajne. Vrijedi prikazano stanje.';

  @override
  String handheldInterimSent(String name) {
    return 'Međuračun za $name ispisuje se na blagajni.';
  }

  @override
  String handheldInterimFailed(String name) {
    return 'Međuračun za $name nije ispisan.';
  }

  @override
  String get handheldOrderedEmpty => 'Još ništa nije naručeno.';

  @override
  String handheldStaleAt(String time) {
    return 'Stanje od $time';
  }

  @override
  String get handheldPlaceWaiting => 'Još nije u kuhinji. Čeka se blagajna …';

  @override
  String get handheldInDoubt =>
      'Je li narudžba stigla, vidjet će se čim blagajna odgovori.';

  @override
  String handheldNotPlacedYet(String name) {
    return 'Za $name još nije naručeno. Ponovno dodirni Naruči.';
  }

  @override
  String handheldCheckIfPlaced(String name) {
    return 'Provjeri na blagajni je li za $name naručeno.';
  }

  @override
  String get handheldNotFound =>
      'Blagajna nije pronađena. Je li uključena i u istoj Wi-Fi mreži?';

  @override
  String get handheldSearchAgain => 'Traži ponovno';

  @override
  String get handheldRescan => 'Skeniraj novi kod';

  @override
  String get handheldRemoved =>
      'Ovaj ručni uređaj više nije prijavljen na blagajni.';

  @override
  String get handheldTryAgain => 'Pokušaj ponovno';

  @override
  String get handheldSignInAgain => 'Ponovno se prijavi.';

  @override
  String get handheldRefusedCounting =>
      'Blagajna upravo radi dnevni zaključak. Pričekaj malo.';

  @override
  String get handheldPayAtRegister => 'Naplati na blagajni.';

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
  String get handheldSplitLess => 'Vrati jedan komad';

  @override
  String get handheldPayBooking => 'Knjiži se …';

  @override
  String get handheldPayWaiting => 'Čeka se blagajna …';

  @override
  String get handheldCardAtRegister => 'Kartica samo na blagajni.';

  @override
  String get handheldPaidPrinting => 'Račun se ispisuje na blagajni.';

  @override
  String get handheldPaidOfflinePrinting =>
      'Nema interneta. Račun se ispisuje na blagajni.';

  @override
  String get handheldPaidPrintAtRegister => 'Ispiši račun na blagajni.';

  @override
  String get handheldPayNotStored =>
      'Ručni uređaj nije mogao spremiti plaćanje. Naplati na blagajni.';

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
      'Je li plaćanje proknjiženo, vidjet će se čim blagajna odgovori.';

  @override
  String handheldPayLineSent(String name) {
    return '$name: je li plaćanje proknjiženo, vidjet će se čim blagajna odgovori.';
  }

  @override
  String handheldPayLinePaid(String name, String change) {
    return '$name: plaćeno. Ostatak $change';
  }

  @override
  String handheldPayLineNotPaid(String name) {
    return 'Za $name još nije plaćeno. Ponovno dodirni Završi.';
  }

  @override
  String handheldPayLineCheck(String name) {
    return 'Provjeri na blagajni je li za $name plaćeno.';
  }

  @override
  String get handheldPayLineShow => 'Prikaži račun';

  @override
  String get handheldPayLineOk => 'U redu';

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
  String get handheldSettlementReload => 'Učitaj ponovno';

  @override
  String get handheldSettlementNoAnswer => 'Nema odgovora od blagajne.';

  @override
  String get handheldSettlementPrinting => 'Obračun se ispisuje na blagajni.';

  @override
  String settingsVersionImbiss(String version) {
    return 'Kassa Imbiss verzija $version';
  }

  @override
  String settingsVersionGastro(String version) {
    return 'Kassa Gastro verzija $version';
  }

  @override
  String get stockTitle => 'Skladište';

  @override
  String get stockViewStock => 'Stanje';

  @override
  String get stockViewShopping => 'Za nabavu';

  @override
  String stockViewShoppingCount(int count) {
    return 'Za nabavu ($count)';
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
  String get stockUnitPieceHelp => 'Lepinje, limenke, boce';

  @override
  String get stockUnitKg => 'Kilogram';

  @override
  String get stockUnitKgHelp => 'Meso, salata, riža (recept u g)';

  @override
  String get stockUnitLiter => 'Litra';

  @override
  String get stockUnitLiterHelp => 'Umak, ulje (recept u ml)';

  @override
  String get stockSymbolPiece => 'kom.';

  @override
  String get stockEmptyTitle => 'Još nema robe';

  @override
  String get stockEmptyBody =>
      'Dodaj sastojke i pića. Svaka prodaja ih zatim skida po receptu.';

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
    return 'Dosad: $amount';
  }

  @override
  String get stockMin => 'Minimalno stanje';

  @override
  String get stockMinHelp =>
      'Ako stanje padne ispod toga, roba ide na popis za kupnju.';

  @override
  String get stockTarget => 'Nadopuni do';

  @override
  String get stockTargetHelp =>
      'Toliko treba biti nakon kupnje. Bez unosa: dvostruko od minimalnog stanja.';

  @override
  String get stockPack => 'Pakiranje';

  @override
  String get stockPackHelp =>
      'Toliko je u jednoj gajbi ili pakiranju. Popis zaokružuje na cijela pakiranja.';

  @override
  String get stockNotSet => 'Nije postavljeno';

  @override
  String get stockUnitLocked =>
      'Jedinica se nakon prvog knjiženja više ne može mijenjati.';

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
  String get stockRename => 'Promijeni naziv';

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
  String get stockPrint => 'Ispiši popis za kupnju';

  @override
  String get stockPrinted => 'Popis za kupnju je ispisan.';

  @override
  String get stockRecipeOptions => 'Izbor';

  @override
  String get stockRecipeNone => 'Bez recepta';

  @override
  String get stockRecipeNothing => 'Ovdje nema ničega';

  @override
  String get stockRecipeNothingBody => 'Artikle dodaješ u dijelu Artikli.';

  @override
  String get stockCountSelf => 'Broji se sam';

  @override
  String get stockCountSelfHelp =>
      'Za pića: svaki prodani komad skida 1 komad.';

  @override
  String stockCountSelfCategory(int count) {
    return 'Cijela kategorija se broji sama ($count)';
  }

  @override
  String stockCountSelfDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Dodano $count roba.',
      few: 'Dodane $count robe.',
      one: 'Dodana $count roba.',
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
