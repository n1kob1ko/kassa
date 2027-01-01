// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'l10n.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class L10nEn extends L10n {
  L10nEn([String locale = 'en']) : super(locale);

  @override
  String get languageSectionTitle => 'Language';

  @override
  String get languageSheetTitle => 'Language';

  @override
  String get languageChangeLabel => 'Change language';

  @override
  String get loginTitle => 'Enter PIN';

  @override
  String get loginHint => 'Everyone has their own PIN';

  @override
  String get loginWrongPin => 'This PIN is not registered.';

  @override
  String get loginFailed => 'That didn\'t work. Please try again.';

  @override
  String loginDigitsEntered(int filled) {
    return '$filled of 4 digits entered';
  }

  @override
  String get shellTabKassa => 'Register';

  @override
  String get shellTabBons => 'Receipts';

  @override
  String get shellTabOverview => 'Overview';

  @override
  String get shellTabItems => 'Items';

  @override
  String get shellTabClose => 'Closing';

  @override
  String get shellOffline => 'No internet. Cash sales still work.';

  @override
  String shellSwitchStaff(String name) {
    return 'Switch staff, signed in: $name';
  }

  @override
  String get shellSettings => 'Settings';

  @override
  String get uiUndo => 'Undo';

  @override
  String get uiKeypadComma => 'Comma';

  @override
  String get uiKeypadDot => 'Dot';

  @override
  String get uiKeypadDelete => 'Delete last digit';

  @override
  String get uiReceiptQr => 'Receipt QR code';

  @override
  String get uiListSeparator => ', ';

  @override
  String kassaItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '$count item',
    );
    return '$_temp0';
  }

  @override
  String kassaCategoryLabel(String name, String items) {
    return '$name, $items';
  }

  @override
  String get kassaFavorites => 'Favorites';

  @override
  String get kassaWithImages => 'With pictures';

  @override
  String get kassaCompact => 'Compact';

  @override
  String get kassaPlusDeposit => '+ deposit';

  @override
  String get kassaNotForSale => 'Not for sale';

  @override
  String kassaOnReceipt(int count) {
    return '$count on the receipt';
  }

  @override
  String get kassaTagVegan => 'VEGAN';

  @override
  String get kassaTagSpicy => 'SPICY';

  @override
  String kassaOneLess(String name) {
    return 'One less: $name';
  }

  @override
  String kassaOneMore(String name) {
    return 'One more: $name';
  }

  @override
  String get kassaReceipt => 'Receipt';

  @override
  String get kassaClearCart => 'Clear receipt';

  @override
  String get kassaCartCleared => 'Receipt cleared';

  @override
  String get kassaEmptyTitle => 'Nothing rung up yet';

  @override
  String get kassaEmptyHint =>
      'Tap an item. Each tap adds it to the receipt once.';

  @override
  String get kassaTotal => 'Total';

  @override
  String kassaDepositIncluded(String amount) {
    return 'incl. deposit $amount';
  }

  @override
  String kassaTaxIncluded(String amount) {
    return 'incl. $amount VAT';
  }

  @override
  String get kassaCash => 'Cash';

  @override
  String get kassaCard => 'Card';

  @override
  String get kassaCardNotSetUp => 'not set up';

  @override
  String get kassaCardLoggedOut => 'not signed in';

  @override
  String get kassaCardNoInternet => 'no internet';

  @override
  String kassaCardFrom(String amount) {
    return 'from $amount';
  }

  @override
  String get kassaCancel => 'Cancel';

  @override
  String get kassaAddToReceipt => 'Add to receipt';

  @override
  String kassaStillToChoose(String groups) {
    return 'Still to choose: $groups';
  }

  @override
  String get kassaPickOne => 'pick one';

  @override
  String get kassaAtMostOne => 'at most one';

  @override
  String kassaAtLeast(int min) {
    return 'at least $min';
  }

  @override
  String kassaUpTo(int max) {
    return 'up to $max';
  }

  @override
  String get kassaPleaseChoose => 'Please choose';

  @override
  String kassaChosenCount(int count) {
    return '$count selected';
  }

  @override
  String kassaOptionChosen(String name) {
    return '$name, selected';
  }

  @override
  String get kassaPayCashTitle => 'Pay cash';

  @override
  String get kassaBackToReceipt => 'Back to receipt';

  @override
  String get kassaAmountDue => 'Amount due';

  @override
  String get kassaGiven => 'Received';

  @override
  String get kassaExact => 'Exact';

  @override
  String get kassaOtherAmount => 'Other amount';

  @override
  String get kassaShowSuggestions => 'Show suggestions';

  @override
  String get kassaStillMissing => 'Remaining';

  @override
  String get kassaChange => 'Change';

  @override
  String get kassaSaveFailed =>
      'The receipt could not be saved. Please try again.';

  @override
  String get kassaFinish => 'Complete';

  @override
  String get kassaFinishAndPrint => 'Complete and print receipt';

  @override
  String get kassaWaitingForCard => 'Waiting for card';

  @override
  String get kassaCardHint =>
      'The customer holds their card or phone to the reader.';

  @override
  String get kassaPaid => 'Paid';

  @override
  String kassaReceiptNumber(int number) {
    return 'Receipt no. $number';
  }

  @override
  String get kassaPaidExact => 'Exact amount';

  @override
  String get kassaGiveChange => 'Give change';

  @override
  String get kassaGiveChangeFromDrawer => 'Give change from the drawer';

  @override
  String get kassaPaidByCard => 'Paid by card';

  @override
  String get kassaNextCustomer => 'Next customer';

  @override
  String get kassaPrinting => 'Printing receipt…';

  @override
  String get kassaPrinted => 'Receipt printed';

  @override
  String get kassaPrintAgain => 'Print again';

  @override
  String get cardAlreadyRunning => 'A card payment is already in progress.';

  @override
  String get cardEmptyReceipt => 'The receipt is empty.';

  @override
  String cardMinimum(String amount) {
    return 'Card payment only from $amount.';
  }

  @override
  String get cardNotStarted => 'The card payment could not be started.';

  @override
  String get cardDeclined => 'The card payment was not completed.';

  @override
  String get cardCancelled => 'Card payment cancelled.';

  @override
  String get cardNoInternet =>
      'No internet. Card payment is not possible right now.';

  @override
  String get cardNotLoggedIn =>
      'SumUp is not signed in. Please sign in under Settings.';

  @override
  String get cardNoReader =>
      'No card reader connected. Please connect one under Settings.';

  @override
  String get cardPermission =>
      'Kassa needs permission for Bluetooth and location.';

  @override
  String get cardFailed => 'The card payment didn\'t work.';

  @override
  String cardFailedDetail(String detail) {
    return 'The card payment didn\'t work. ($detail)';
  }

  @override
  String get printNotSetUp => 'No receipt printer set up.';

  @override
  String get printUnreachable =>
      'Printer not ready. Is it switched on and connected?';

  @override
  String get printNoPermission =>
      'Kassa is not allowed to use the printer. Please grant permission.';

  @override
  String get printPaperOut => 'Printer not ready. Out of paper.';

  @override
  String get printCoverOpen => 'Printer not ready. The cover is open.';

  @override
  String get printTimeout => 'Printer not ready. It is not responding.';

  @override
  String outageTitle(String since) {
    return 'Signature down since $since';
  }

  @override
  String get outageSellOn => 'You can keep selling as usual.';

  @override
  String get outageKeepsWorking =>
      'Kassa keeps working. Please tell the manager.';

  @override
  String get outageRejected =>
      'A-Trust rejected the login details. Please get the manager.';

  @override
  String get outageNotYet => 'Not working yet.';

  @override
  String get outageBack => 'Signature is working again.';

  @override
  String get outageRetry => 'Check again';

  @override
  String get outageRepin => 'Re-enter PIN';

  @override
  String get unclearTitle => 'Did this card payment go through?';

  @override
  String unclearStarted(String time, String name) {
    return 'Started at $time by $name';
  }

  @override
  String unclearMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'and $count more',
    );
    return '$_temp0';
  }

  @override
  String unclearNoAnswer(String amount, String time) {
    return 'Kassa got no answer from SumUp. Check under Sales in the SumUp app whether $amount arrived at $time.';
  }

  @override
  String get unclearUnreadable =>
      'The receipt can no longer be rebuilt because the menu has changed. Choose No. If the money arrived at SumUp, refund it in the SumUp app and charge again.';

  @override
  String get unclearFailed => 'That didn\'t work. Please try again.';

  @override
  String get unclearYes => 'Yes, it arrived';

  @override
  String get unclearNo => 'No, it didn\'t arrive';

  @override
  String get unclearEffectPaidPrint =>
      'Kassa records the receipt as a card payment and prints it.';

  @override
  String get unclearEffectPaid =>
      'Kassa records the receipt as a card payment.';

  @override
  String get unclearEffectRestore =>
      'Kassa discards the payment and puts the items back on the receipt.';

  @override
  String get unclearEffectDiscard =>
      'Kassa discards the payment. The current receipt stays as it is.';

  @override
  String get unclearConfirm => 'Confirm';

  @override
  String get unclearBack => 'Back';

  @override
  String get dateMonthJanuary => 'January';

  @override
  String get dateMonthFebruary => 'February';

  @override
  String get dateMonthMarch => 'March';

  @override
  String get dateMonthApril => 'April';

  @override
  String get dateMonthMay => 'May';

  @override
  String get dateMonthJune => 'June';

  @override
  String get dateMonthJuly => 'July';

  @override
  String get dateMonthAugust => 'August';

  @override
  String get dateMonthSeptember => 'September';

  @override
  String get dateMonthOctober => 'October';

  @override
  String get dateMonthNovember => 'November';

  @override
  String get dateMonthDecember => 'December';

  @override
  String get dateWeekdayMonday => 'Monday';

  @override
  String get dateWeekdayTuesday => 'Tuesday';

  @override
  String get dateWeekdayWednesday => 'Wednesday';

  @override
  String get dateWeekdayThursday => 'Thursday';

  @override
  String get dateWeekdayFriday => 'Friday';

  @override
  String get dateWeekdaySaturday => 'Saturday';

  @override
  String get dateWeekdaySunday => 'Sunday';

  @override
  String get dateWeekdayShortMonday => 'Mon';

  @override
  String get dateWeekdayShortTuesday => 'Tue';

  @override
  String get dateWeekdayShortWednesday => 'Wed';

  @override
  String get dateWeekdayShortThursday => 'Thu';

  @override
  String get dateWeekdayShortFriday => 'Fri';

  @override
  String get dateWeekdayShortSaturday => 'Sat';

  @override
  String get dateWeekdayShortSunday => 'Sun';

  @override
  String dateWeekdayDayMonth(String weekday, int day, String month) {
    return '$weekday, $day $month';
  }

  @override
  String get bonsTitle => 'Receipts';

  @override
  String bonsToday(String day) {
    return 'Today, $day';
  }

  @override
  String bonsDayLabel(String weekday, int day, String month) {
    return '$weekday, $day $month';
  }

  @override
  String get bonsChooseDay => 'Choose day';

  @override
  String get bonsNoneThatDay => 'There are no receipts on this day.';

  @override
  String get bonsNoneToday => 'No receipts yet today.';

  @override
  String get bonsNoneForFilter => 'No receipts match this filter.';

  @override
  String get bonsFilterAll => 'All';

  @override
  String get bonsCash => 'Cash';

  @override
  String get bonsCard => 'Card';

  @override
  String get bonsCashAndCard => 'Cash + card';

  @override
  String get bonsVoided => 'Voided';

  @override
  String get bonsVoidReceipt => 'Void';

  @override
  String get bonsKindStart => 'Start receipt';

  @override
  String get bonsKindMonth => 'Monthly receipt';

  @override
  String get bonsKindYear => 'Annual receipt';

  @override
  String get bonsKindZero => 'Zero receipt';

  @override
  String get bonsKindCollective => 'Collective receipt';

  @override
  String get bonsKindClosing => 'Final receipt';

  @override
  String bonsNumberShort(int number) {
    return 'No. $number';
  }

  @override
  String get bonsPrint => 'Print';

  @override
  String get bonsVoid => 'Void';

  @override
  String get bonsNothingSelected => 'Tap a receipt to view it.';

  @override
  String bonsTime(String time) {
    return '$time';
  }

  @override
  String get bonsDeposit => 'Deposit';

  @override
  String bonsTaxRate(int percent) {
    return '$percent % VAT';
  }

  @override
  String get bonsPayment => 'Payment';

  @override
  String bonsVoidOf(String number) {
    return 'Void of receipt no. $number';
  }

  @override
  String bonsVoidedBy(String name) {
    return 'Voided by $name';
  }

  @override
  String bonsCreatedBy(String name) {
    return 'Created by $name';
  }

  @override
  String bonsRungUpBy(String name) {
    return 'Rung up by $name';
  }

  @override
  String get bonsVoidedNotCounted =>
      'Voided. This receipt does not count towards revenue.';

  @override
  String bonsVoidedByNotCounted(String name) {
    return 'Voided by $name. This receipt does not count towards revenue.';
  }

  @override
  String bonsCashBoxId(String id) {
    return 'Register ID $id';
  }

  @override
  String get bonsTestReceipt => 'Test receipt';

  @override
  String get bonsDeviceFailed => 'Signature device failed';

  @override
  String get bonsOutageTitle => 'Signature device outage';

  @override
  String bonsOutageStart(String number, String time) {
    return 'Start: receipt no. $number, $time';
  }

  @override
  String bonsOutageEnd(String number, String time) {
    return 'End: receipt no. $number, $time';
  }

  @override
  String bonsOutageCount(String count) {
    return 'Receipts without signature: $count';
  }

  @override
  String get bonsProbeSignature => 'Test receipt with trial signature.';

  @override
  String get bonsQrOnPaper => 'The QR code is also on the printed receipt.';

  @override
  String get bonsVoidFailed => 'The void could not be saved. Please try again.';

  @override
  String get bonsVoidOlderThanProbe =>
      'This receipt is older than the trial signature and cannot be voided.';

  @override
  String get bonsVoidFromTestTime =>
      'This receipt is from the test period and cannot be voided.';

  @override
  String bonsVoidQuestion(int number) {
    return 'Void receipt no. $number?';
  }

  @override
  String bonsVoidCashBack(String amount) {
    return 'You give back $amount in cash.';
  }

  @override
  String get bonsVoidCardHint =>
      'The money is not refunded automatically. Please refund the payment in the SumUp app.';

  @override
  String get bonsVoidConfirmCard => 'Void, I\'ll refund in SumUp';

  @override
  String get bonsVoidConfirm => 'Yes, void';

  @override
  String get itemsTitle => 'Items';

  @override
  String get itemsWithChoice => 'With choices';

  @override
  String itemsPlusDeposit(String amount) {
    return 'plus $amount deposit';
  }

  @override
  String get itemsColumnItem => 'Item';

  @override
  String get itemsPrice => 'Price';

  @override
  String get itemsFavorite => 'Favorite';

  @override
  String get itemsInSale => 'For sale';

  @override
  String itemsFavoriteRemove(String name) {
    return 'Remove $name from favorites';
  }

  @override
  String itemsFavoriteAdd(String name) {
    return 'Add $name to favorites';
  }

  @override
  String itemsInSaleLabel(String name) {
    return '$name for sale';
  }

  @override
  String get itemsChangePrice => 'Change price';

  @override
  String itemsDepositToggle(String amount) {
    return 'Deposit $amount';
  }

  @override
  String get itemsVegan => 'Vegan';

  @override
  String get itemsSpicy => 'Spicy';

  @override
  String get itemsTaxRate => 'Tax rate';

  @override
  String get itemsChoiceWhenRinging => 'Choices when ringing up';

  @override
  String itemsChoiceGroups(String groups) {
    return '$groups.';
  }

  @override
  String get itemsWriteFailed => 'That didn\'t work. Please try again.';

  @override
  String itemsNewPrice(String amount) {
    return 'New price, currently $amount';
  }

  @override
  String get itemsApply => 'Apply';

  @override
  String get itemsNewItem => 'New item';

  @override
  String get itemsNewCategory => 'Category';

  @override
  String get itemsEditCategory => 'Edit category';

  @override
  String get itemsName => 'Name';

  @override
  String get itemsSave => 'Save';

  @override
  String get itemsCreate => 'Add';

  @override
  String get itemsNext => 'Next';

  @override
  String get itemsChangeName => 'Change name';

  @override
  String get itemsCategory => 'Category';

  @override
  String get itemsRemove => 'Remove item';

  @override
  String itemsRemoved(String name) {
    return '$name removed';
  }

  @override
  String itemsRemovedList(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Removed items ($count)',
      one: 'Removed item (1)',
    );
    return '$_temp0';
  }

  @override
  String get itemsRestore => 'Restore';

  @override
  String get itemsMoveTitle => 'Which category?';

  @override
  String get categorySheetNewTitle => 'New category';

  @override
  String get categorySheetEditTitle => 'Edit category';

  @override
  String get categoryTicketTo => 'Ticket goes to';

  @override
  String get categoryTicketToHint =>
      'Applies to this register. You can also change it in Settings under Kitchen.';

  @override
  String get categoryRemove => 'Remove category';

  @override
  String categoryRemoveBlocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count items are still in it. You can remove the category once it is empty.',
      one: '1 item is still in it. You can remove the category once it is empty.',
    );
    return '$_temp0';
  }

  @override
  String categoryRemoved(String name) {
    return '$name removed';
  }

  @override
  String get overviewTitle => 'Overview';

  @override
  String get overviewRangeToday => 'Today';

  @override
  String get overviewRange7 => '7 days';

  @override
  String get overviewRange30 => '30 days';

  @override
  String get overviewLast7 => 'Last 7 days';

  @override
  String get overviewLast30 => 'Last 30 days';

  @override
  String overviewHourRange(int from, int to) {
    return '$from:00–$to:00';
  }

  @override
  String overviewSameAsWeekday(String weekday) {
    return 'Same as last $weekday';
  }

  @override
  String overviewMoreThanWeekday(int percent, String weekday) {
    return '$percent % more than last $weekday';
  }

  @override
  String overviewLessThanWeekday(int percent, String weekday) {
    return '$percent % less than last $weekday';
  }

  @override
  String overviewSameAsDaysBefore(int days) {
    return 'Same as the $days days before';
  }

  @override
  String overviewMoreThanDaysBefore(int percent, int days) {
    return '$percent % more than the $days days before';
  }

  @override
  String overviewLessThanDaysBefore(int percent, int days) {
    return '$percent % less than the $days days before';
  }

  @override
  String get overviewRevenue => 'Revenue';

  @override
  String get overviewReceipts => 'Receipts';

  @override
  String get overviewPerReceipt => 'Per receipt';

  @override
  String get overviewVoids => 'Voids';

  @override
  String get overviewPerHour => 'Revenue per hour';

  @override
  String get overviewPerDay => 'Revenue per day';

  @override
  String get overviewNoneInRange => 'No receipts in this period yet.';

  @override
  String overviewBarLabel(String label, String amount) {
    return '$label, $amount';
  }

  @override
  String get overviewLoadFailed => 'The figures could not be loaded.';

  @override
  String get overviewRetry => 'Try again';

  @override
  String get overviewPayments => 'Payment methods';

  @override
  String get overviewNoReceipts => 'No receipts yet.';

  @override
  String get overviewTopItems => 'Best sellers';

  @override
  String get overviewByCategory => 'By category';

  @override
  String closeClockTime(String time) {
    return '$time';
  }

  @override
  String closeBonCount(int count, String formatted) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$formatted receipts',
      one: '1 receipt',
    );
    return '$_temp0';
  }

  @override
  String get closeReasonBank => 'Bank';

  @override
  String get closeReasonPurchase => 'Purchase';

  @override
  String get closeReasonChange => 'Float';

  @override
  String get closeReasonOther => 'Other';

  @override
  String get closeCashIn => 'Cash in';

  @override
  String get closeCashOut => 'Cash out';

  @override
  String get closeCloseSheet => 'Close';

  @override
  String get closeAmount => 'Amount';

  @override
  String get closeReason => 'Reason';

  @override
  String get closeSaveCashIn => 'Save cash in';

  @override
  String get closeSaveCashOut => 'Save cash out';

  @override
  String get closeFloatTitle => 'Float';

  @override
  String get closeFloatQuestionDrawer =>
      'How much float was in the drawer this morning?';

  @override
  String get closeFloatQuestion => 'How much float was there this morning?';

  @override
  String get closeSaveFloat => 'Save float';

  @override
  String get closeNothingTyped => 'Nothing entered yet';

  @override
  String get closeExact => 'Exactly right';

  @override
  String get closeMissing => 'Short by';

  @override
  String get closeTooMuchDrawer => 'Too much in the drawer';

  @override
  String get closeTooMuchCash => 'Too much cash';

  @override
  String get closeCountDrawer => 'Count cash drawer';

  @override
  String get closeCountCash => 'Count cash';

  @override
  String closeStep(int step, int total) {
    return 'Step $step of $total';
  }

  @override
  String get closeExpectedDrawer => 'Expected in drawer';

  @override
  String get closeExpectedCash => 'Expected in cash';

  @override
  String get closeCounted => 'Counted';

  @override
  String get closeNext => 'Next';

  @override
  String get closeLeaveInDrawer => 'Leave in drawer';

  @override
  String get closeFloatForTomorrow => 'Float for tomorrow';

  @override
  String get closeDifferenceToExpected => 'Difference to expected';

  @override
  String get closeLeaveQuestionDrawer =>
      'How much stays in the drawer as float?';

  @override
  String get closeLeaveQuestion => 'How much stays as float?';

  @override
  String get closeMoreThanCounted => 'You cannot leave more than was counted.';

  @override
  String get closeYouTakeOut => 'You take out';

  @override
  String get closeBack => 'Back';

  @override
  String get closeCloseDay => 'Close day';

  @override
  String get closeDayClosed => 'Day closed';

  @override
  String get closeDayIsClosed => 'The day is closed.';

  @override
  String get closeNoOpenDay => 'There is no open day.';

  @override
  String get closeNextDayStarts =>
      'The next day starts with the first receipt.';

  @override
  String closeTakenOut(String amount) {
    return 'Taken out: $amount';
  }

  @override
  String closeTomorrowDrawer(String amount) {
    return 'Tomorrow there will be $amount float in the drawer.';
  }

  @override
  String closeTomorrow(String amount) {
    return 'Tomorrow there will be $amount float.';
  }

  @override
  String closeClosedBy(String name, String time) {
    return 'Closed by $name at $time';
  }

  @override
  String get closePrintReport => 'Print report';

  @override
  String get closeToKassa => 'To the register';

  @override
  String get closeReportPrinted => 'Report printed.';

  @override
  String get closeTitle => 'Closing';

  @override
  String get closeDay => 'Day';

  @override
  String get closeMonth => 'Month';

  @override
  String get closePastDays => 'Past days';

  @override
  String get closePastDaysNone => 'There is no closed day yet.';

  @override
  String get closePastDaysMore => 'Show older days';

  @override
  String get closeClosedPill => 'Closed';

  @override
  String get closeLoadFailed =>
      'That didn\'t work. Please open this area again.';

  @override
  String get closeDrawer => 'Cash drawer';

  @override
  String get closeCash => 'Cash';

  @override
  String get closeFloatMorning => 'Float this morning';

  @override
  String get closeStillOpen => 'Still open';

  @override
  String get closeCashTakings => 'Cash takings';

  @override
  String closeDeposited(String reason) {
    return 'Cash in: $reason';
  }

  @override
  String closeWithdrawn(String reason) {
    return 'Cash out: $reason';
  }

  @override
  String get closeDifference => 'Difference';

  @override
  String get closeIncome => 'Income';

  @override
  String get closeTotal => 'Total';

  @override
  String get closeTax => 'Tax';

  @override
  String get closeRevenue => 'Revenue';

  @override
  String get closeOfWhichVat => 'of which VAT';

  @override
  String closeVatRate(int percent) {
    return 'VAT $percent %';
  }

  @override
  String get closeDepositNoVat => 'Deposit, no VAT';

  @override
  String get closeForgotten => 'The last day has not been closed yet.';

  @override
  String get closeNow => 'Close now';

  @override
  String get dateMonthShortJanuary => 'Jan';

  @override
  String get dateMonthShortFebruary => 'Feb';

  @override
  String get dateMonthShortMarch => 'Mar';

  @override
  String get dateMonthShortApril => 'Apr';

  @override
  String get dateMonthShortMay => 'May';

  @override
  String get dateMonthShortJune => 'Jun';

  @override
  String get dateMonthShortJuly => 'Jul';

  @override
  String get dateMonthShortAugust => 'Aug';

  @override
  String get dateMonthShortSeptember => 'Sep';

  @override
  String get dateMonthShortOctober => 'Oct';

  @override
  String get dateMonthShortNovember => 'Nov';

  @override
  String get dateMonthShortDecember => 'Dec';

  @override
  String closeMonthYear(String month, int year) {
    return '$month $year';
  }

  @override
  String closePeriodSameYear(String from, String to, int year) {
    return '$from to $to $year';
  }

  @override
  String closePeriodTwoYears(String from, String to) {
    return '$from to $to';
  }

  @override
  String closePeriodDates(String from, String to) {
    return '$from to $to';
  }

  @override
  String get closeMonthlyReport => 'Monthly report';

  @override
  String get closeReport => 'Report';

  @override
  String get closePeriod => 'Period';

  @override
  String closeFirstMonthlyReport(String date) {
    return 'The first monthly report is available from $date.';
  }

  @override
  String closeDayMonth(int day, String month) {
    return '$day $month';
  }

  @override
  String get closeNoReceiptsInPeriod => 'There are no receipts in this period.';

  @override
  String get closeRangeHint => 'Tap the first month, then the last.';

  @override
  String closeMonthAvailableHint(String month, String date) {
    return '$month is available from $date, once the month is over.';
  }

  @override
  String get closeTestMode => 'Test mode';

  @override
  String get closePeriodPrinted => 'Report printed.';

  @override
  String get closeSignatureYear => 'Annual signature receipt';

  @override
  String get closeSignatureMonth => 'Monthly signature receipt';

  @override
  String get closeSignatureComes =>
      'Comes automatically with the next receipt.';

  @override
  String closeSignatureCreated(String date, String time, int number) {
    return 'Created on $date at $time, receipt no. $number';
  }

  @override
  String get closePrint => 'Print';

  @override
  String get closeDays => 'Days';

  @override
  String get closeMonths => 'Months';

  @override
  String get closeScreenOnly => 'on screen only, not on paper';

  @override
  String get closeAlsoOnPaper => 'also on paper';

  @override
  String get closeOneMonth => 'One month';

  @override
  String get closeFromTo => 'From – to';

  @override
  String get closeYearBefore => 'Previous year';

  @override
  String get closeYearAfter => 'Next year';

  @override
  String get closeNoPrinter => 'No printer set up.';

  @override
  String get settingsTitle => 'Settings';

  @override
  String settingsRegisterAt(String business) {
    return 'Kassa 1 at $business';
  }

  @override
  String get settingsDevices => 'Devices on this register';

  @override
  String get settingsDrawer => 'Cash drawer';

  @override
  String get settingsDrawerHelp => 'Turn off if there is no cash drawer.';

  @override
  String get settingsDeviceTest => 'Test devices';

  @override
  String get settingsDeviceTestHelp => 'Test print, open drawer.';

  @override
  String get settingsDisplay => 'Display';

  @override
  String get settingsImages => 'Items with pictures';

  @override
  String get settingsImagesHelp => 'Large buttons with a photo.';

  @override
  String get settingsView => 'Appearance';

  @override
  String get settingsViewHelp =>
      'Dark is easier on the eyes in the evening and in dark rooms.';

  @override
  String get settingsThemeSystem => 'Like the tablet';

  @override
  String get settingsThemeLight => 'Light';

  @override
  String get settingsThemeDark => 'Dark';

  @override
  String get settingsRegister => 'Register';

  @override
  String get settingsVoidChef => 'Only the manager can void';

  @override
  String get settingsVoidChefHelp => 'Staff then cannot void receipts.';

  @override
  String get settingsPayments => 'Payments';

  @override
  String get settingsSplitPayment => 'Part cash, rest by card';

  @override
  String get settingsCardTip => 'Tip on card payments';

  @override
  String get settingsDiscount => 'Discount';

  @override
  String get settingsOpenAmount => 'Open amount';

  @override
  String get settingsAccessOff => 'Off';

  @override
  String get settingsAccessAll => 'Everyone';

  @override
  String get settingsAccessChef => 'Manager only';

  @override
  String get settingsKind => 'Register type';

  @override
  String get settingsKindImbiss => 'Snack bar';

  @override
  String get settingsKindImbissHelp => 'Ring up and pay straight away';

  @override
  String get settingsKindRestaurant => 'Restaurant';

  @override
  String get settingsKindRestaurantHelp => 'Tables and open orders';

  @override
  String settingsKindBlocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count orders are open. Pay or cancel them first.',
      one: '1 order is open. Pay or cancel it first.',
    );
    return '$_temp0';
  }

  @override
  String get settingsKindPlanLocked =>
      'Restaurant is a separate plan. Ask your provider.';

  @override
  String settingsKindPlanPending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Your plan is Snack bar. The register switches to Snack bar once the $count open orders are paid or cancelled.',
      one: 'Your plan is Snack bar. The register switches to Snack bar once the open order is paid or cancelled.',
    );
    return '$_temp0';
  }

  @override
  String get settingsKindPlanRestaurant =>
      'Your plan is Restaurant. You can set a single register to Snack bar, for example at the pick-up counter.';

  @override
  String get settingsTables => 'Tables';

  @override
  String get settingsTableCount => 'Number of tables';

  @override
  String get settingsOrderCancel => 'Cancel ordered items';

  @override
  String get settingsDepositReturn => 'Deposit return';

  @override
  String get settingsVoucher => 'Voucher';

  @override
  String get settingsVoucherInfo => 'Sell and redeem vouchers';

  @override
  String get settingsInvoice => 'Invoice to a business';

  @override
  String get settingsInvoiceInfo =>
      'Print the receipt with the customer\'s name and address';

  @override
  String get settingsReceiptTitle => 'Customer receipt';

  @override
  String get settingsReceiptAlways => 'Always print';

  @override
  String get settingsReceiptAlwaysInfo => 'After every sale, as before';

  @override
  String get settingsReceiptBoth => 'Print and digital';

  @override
  String get settingsReceiptBothInfo => 'Print and also show the QR code';

  @override
  String get settingsReceiptDigital => 'Digital, print on request';

  @override
  String get settingsReceiptDigitalInfo =>
      'Show the QR code, print only on tap';

  @override
  String get settingsReceiptNeedsServer =>
      'Only works when Kassa is connected to the server.';

  @override
  String get settingsReceiptQrHint =>
      'The customer must be able to see the QR code on the screen.';

  @override
  String settingsVersion(String version) {
    return 'Kassa version $version';
  }

  @override
  String get kitchenTitle => 'KITCHEN';

  @override
  String get kitchenVoided => 'VOID';

  @override
  String get kitchenCopy => 'COPY';

  @override
  String get kitchenSample => 'SAMPLE';

  @override
  String kitchenTable(int number) {
    return 'Table $number';
  }

  @override
  String kitchenCounter(int number) {
    return 'Counter $number';
  }

  @override
  String kitchenMovedTo(String from, String to) {
    return '$from is now $to';
  }

  @override
  String get settingsKitchen => 'Kitchen';

  @override
  String get settingsKitchenMode => 'Kitchen ticket';

  @override
  String get settingsKitchenOff => 'Off';

  @override
  String get settingsKitchenAtReceiptPrinter => 'On receipt printer';

  @override
  String get settingsKitchenAtKitchenPrinter => 'On kitchen printer';

  @override
  String get settingsKitchenLanguage => 'Kitchen ticket language';

  @override
  String get settingsKitchenNoPrinter =>
      'No kitchen printer set up. No kitchen ticket will print.';

  @override
  String get settingsKitchenCategories => 'Categories for the kitchen';

  @override
  String get settingsKitchenCategoryOn => 'go on the kitchen ticket';

  @override
  String get settingsKitchenCategoryOff => 'not on the kitchen ticket';

  @override
  String get settingsKitchenPreview => 'Preview';

  @override
  String get settingsKitchenSample => 'Print sample';

  @override
  String get settingsKitchenSamplePrinting => 'Printing…';

  @override
  String get settingsKitchenSamplePrinted => 'Sample printed.';

  @override
  String get kassaKitchenNotPrinted => 'Kitchen ticket not printed';

  @override
  String get kassaKitchenPrint => 'Print kitchen ticket';

  @override
  String get kassaKitchenPrinting => 'Printing kitchen ticket…';

  @override
  String get kassaKitchenPrinted => 'Kitchen ticket printed.';

  @override
  String get bonsKitchenNothing =>
      'Nothing on this receipt is for the kitchen.';

  @override
  String get settingsKitchenNoReceiptPrinter =>
      'No receipt printer set up. No kitchen ticket will print.';

  @override
  String kassaKitchenLateMore(int count) {
    return 'More kitchen tickets not printed: $count';
  }

  @override
  String get kassaKitchenDismiss => 'Dismiss';

  @override
  String get tipGuestPays => 'Guest pays';

  @override
  String get tipTip => 'Tip';

  @override
  String get tipNone => 'No tip';

  @override
  String tipToTerminal(String amount) {
    return 'To terminal $amount';
  }

  @override
  String tipConfirm(String amount) {
    return 'Tip $amount?';
  }

  @override
  String get tipConfirmYes => 'Yes, that\'s right';

  @override
  String get tipConfirmNo => 'Change';

  @override
  String get tipTooLow => 'The amount is less than the total.';

  @override
  String kassaTipDone(String amount) {
    return 'incl. tip $amount';
  }

  @override
  String unclearTip(String amount) {
    return 'Including tip $amount';
  }

  @override
  String get closeReasonTip => 'Tip';

  @override
  String get splitWhole => 'Full amount';

  @override
  String get splitPart => 'Part cash';

  @override
  String get splitCashPart => 'Cash part';

  @override
  String get splitRest => 'Rest by card';

  @override
  String splitGo(String amount) {
    return 'Continue to card $amount';
  }

  @override
  String get splitNeedCash => 'Enter the cash part.';

  @override
  String splitRestTooSmall(String amount) {
    return 'Rest by card at least $amount.';
  }

  @override
  String splitCardFailed(String amount) {
    return 'Card not paid. Give back $amount in cash or try again.';
  }

  @override
  String kassaCashPartDone(String amount) {
    return 'Cash part $amount';
  }

  @override
  String unclearCashPart(String amount) {
    return 'Cash part $amount has already been taken.';
  }

  @override
  String unclearReturnCash(String amount) {
    return 'Give back $amount in cash.';
  }

  @override
  String bonsVoidMixedCash(String amount) {
    return 'Give back $amount in cash.';
  }

  @override
  String bonsVoidCardBack(String amount) {
    return 'Refund $amount in SumUp.';
  }

  @override
  String bonsVoidCardBackTip(String amount, String tip) {
    return 'Refund $amount in SumUp, incl. tip $tip.';
  }

  @override
  String bonsVoidCashIn(String amount) {
    return 'You get $amount back in cash.';
  }

  @override
  String bonsVoidVoucherBack(String code, String amount) {
    return 'Voucher $code gets $amount back.';
  }

  @override
  String bonsVoidVoucherSold(String code) {
    return 'Voucher $code is no longer valid afterwards. Please take the voucher slip back.';
  }

  @override
  String get discountTitle => 'Discount';

  @override
  String discountOn(String what) {
    return 'Discount on: $what';
  }

  @override
  String get discountWholeReceipt => 'whole receipt';

  @override
  String get discountReason => 'Reason';

  @override
  String get discountReasonRegular => 'Regular';

  @override
  String get discountReasonStaff => 'Staff';

  @override
  String get discountReasonComplaint => 'Complaint';

  @override
  String get discountReasonPromotion => 'Promotion';

  @override
  String get discountReasonInvitation => 'On the house';

  @override
  String get discountHeight => 'How much';

  @override
  String get discountAmount => 'Amount';

  @override
  String get discountNew => 'New';

  @override
  String get discountRemove => 'Remove';

  @override
  String get discountApply => 'Apply';

  @override
  String get discountLineHint =>
      'For a single line, tap that line on the receipt.';

  @override
  String discountRowPercent(int percent, String reason) {
    return '−$percent % $reason';
  }

  @override
  String discountRowAmount(String reason) {
    return 'Discount $reason';
  }

  @override
  String get openAmountTitle => 'Open amount';

  @override
  String get openAmountAmount => 'Amount';

  @override
  String get openAmountTax => 'Tax rate';

  @override
  String get openAmountAdd => 'Add to receipt';

  @override
  String get openAmountNeedTax => 'Choose a tax rate';

  @override
  String openAmountLine(int percent) {
    return 'Misc. $percent %';
  }

  @override
  String get closeDiscounts => 'Discounts';

  @override
  String get closeCardTip => 'Card tips';

  @override
  String get closeCardAccount => 'To card account';

  @override
  String get bonsSubtotal => 'Subtotal';

  @override
  String get bonsTipIncluded => 'of which tip';

  @override
  String get kassaMore => 'More';

  @override
  String get kassaDepositReturn => 'Deposit return';

  @override
  String get depositReturnTotal => 'Refund';

  @override
  String get depositReturnAdd => 'Add to receipt';

  @override
  String kassaPayOut(String amount) {
    return 'Pay out cash $amount';
  }

  @override
  String get kassaDepositReturnDenied =>
      'Deposit return is not enabled for you.';

  @override
  String get kassaPayOutDone => 'Pay out';

  @override
  String get kassaVoucher => 'Voucher';

  @override
  String get voucherSell => 'Sell';

  @override
  String get voucherCheck => 'Check';

  @override
  String get voucherOther => 'Other amount';

  @override
  String get voucherAdd => 'Add to receipt';

  @override
  String voucherRange(String min, String max) {
    return 'From $min to $max';
  }

  @override
  String get voucherNotWithRedeem =>
      'This receipt is being paid with a voucher.';

  @override
  String get voucherCode => 'Code';

  @override
  String get voucherValue => 'Value';

  @override
  String get voucherBalance => 'Balance';

  @override
  String get voucherUnknown => 'The register does not know this voucher.';

  @override
  String get voucherReadFailed => 'That didn\'t work. Please try again.';

  @override
  String get voucherStateActive => 'Valid';

  @override
  String get voucherStateEmpty => 'Used up';

  @override
  String get voucherStateVoided => 'Voided';

  @override
  String get voucherStateOverdrawn => 'Overdrawn';

  @override
  String get voucherIsTest => 'Test voucher';

  @override
  String get voucherMoveSale => 'Sold';

  @override
  String get voucherMoveRedeem => 'Redeemed';

  @override
  String get voucherMoveVoidSale => 'Sale voided';

  @override
  String get voucherMoveVoidRedeem => 'Redemption voided';

  @override
  String get voucherMoveOther => 'Other entry';

  @override
  String get voucherPrint => 'Print voucher';

  @override
  String get bonsVoidVoucherRedeemed =>
      'The voucher has already been redeemed. This receipt cannot be voided.';

  @override
  String get bonsVoucherPrinted => 'Voucher printed';

  @override
  String get kassaPayVoucher => 'Voucher';

  @override
  String get voucherRedeemTitle => 'Redeem voucher';

  @override
  String get voucherDue => 'To pay';

  @override
  String get voucherUse => 'Redeemed now';

  @override
  String get voucherLeft => 'Left on voucher';

  @override
  String voucherRedeemAll(String amount) {
    return 'Redeem $amount';
  }

  @override
  String voucherRedeemPart(String amount, String rest) {
    return 'Redeem $amount, $rest left to pay';
  }

  @override
  String get voucherEmpty => 'This voucher is used up.';

  @override
  String get voucherVoided => 'This voucher has been voided.';

  @override
  String get voucherTestOnly => 'This is a test voucher.';

  @override
  String get voucherLiveOnly => 'This voucher is not valid in test mode.';

  @override
  String get voucherAlreadyOnReceipt =>
      'This voucher is already on the receipt.';

  @override
  String get kassaDue => 'Still to pay';

  @override
  String get kassaFinishVoucher => 'Finish with voucher';

  @override
  String get kassaPaidByVoucher => 'Paid with voucher';

  @override
  String get voucherChanged => 'The balance has changed. Please check again.';

  @override
  String unclearVoucherPart(String amount) {
    return 'With voucher $amount';
  }

  @override
  String voucherWithCode(String code) {
    return 'Voucher $code';
  }

  @override
  String get invoiceButton => 'Invoice to company';

  @override
  String get invoiceRecipient => 'Invoice to';

  @override
  String get invoicePrint => 'Print invoice';

  @override
  String get invoiceChange => 'Change';

  @override
  String get invoicePrinted => 'Invoice printed.';

  @override
  String get invoiceHint400 =>
      'Over 400 €: An invoice needs the customer\'s name and address.';

  @override
  String get customerPickerTitle => 'Choose business customer';

  @override
  String get customerAll => 'All';

  @override
  String get customerNew => 'New customer';

  @override
  String get customerEmpty => 'No business customer saved yet.';

  @override
  String get customerFormTitle => 'Invoice recipient';

  @override
  String get customerName => 'Company name';

  @override
  String get customerAddress1 => 'Street and number';

  @override
  String get customerAddress2 => 'Postcode and city';

  @override
  String get customerVatId => 'VAT ID (if any)';

  @override
  String get customerKeep => 'Save as business customer';

  @override
  String get customerSave => 'Apply';

  @override
  String get customerCancel => 'Cancel';

  @override
  String get customerSaveFailed => 'That didn\'t work. Please try again.';

  @override
  String get customerNameMissing => 'Please enter the name.';

  @override
  String get customerAddressMissing => 'Please enter the address.';

  @override
  String get customerVatIdMissing =>
      'Over 10,000 € the invoice needs the customer\'s VAT ID.';

  @override
  String get customerTooLong => 'The text is too long.';

  @override
  String get kassaReceiptQrCaption => 'Take your receipt on your phone';

  @override
  String get kassaPrintReceiptNow => 'Print receipt';

  @override
  String get kassaReceiptOfflinePrinted => 'No internet, printing receipt.';

  @override
  String get kassaReceiptOfflineLater =>
      'No internet: the digital receipt will be available later.';

  @override
  String get bonsDeliveryTitle => 'Receipt';

  @override
  String get bonsDeliveryPrinted => 'Printed';

  @override
  String get bonsDeliveryDigital => 'Offered digitally';

  @override
  String get closeVoucherPaid => 'Paid with voucher';

  @override
  String get closeVoucherSold => 'Vouchers sold';

  @override
  String get closeDepositReturn => 'Deposit return';

  @override
  String get closeTaxVouchers => 'of which vouchers';

  @override
  String get bonsPaymentVoucher => 'Voucher';

  @override
  String get bonsFilterVoucher => 'Voucher';

  @override
  String get bonsCashPaidOut => 'Cash paid out';

  @override
  String get bonsVoucherLeft => 'Remaining balance';

  @override
  String get tablesInstantSale => 'Quick sale';

  @override
  String get tablesNewCounterOrder => 'New counter order';

  @override
  String tablesTable(int number) {
    return 'Table $number';
  }

  @override
  String tablesCounter(int number) {
    return 'Counter $number';
  }

  @override
  String tablesSince(String time) {
    return 'since $time';
  }

  @override
  String get tablesNotOrdered => 'Not sent';

  @override
  String get tablesKitchenMissing => 'Kitchen ticket missing';

  @override
  String tablesHandheldReceiptMissing(int number, String name) {
    return 'Receipt $number for $name from a handheld is not printed.';
  }

  @override
  String tablesHandheldReceiptMissingPlain(int number) {
    return 'Receipt $number from a handheld is not printed.';
  }

  @override
  String get tablesInterim => 'Interim bill';

  @override
  String get tablesCardPending => 'Card payment open';

  @override
  String get tablesBackToTables => 'Tables';

  @override
  String get closeOrders => 'Orders';

  @override
  String get closeOpenOrders => 'Open orders';

  @override
  String closeOpenOrdersHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count orders stay open and will be there again tomorrow.',
      one: '1 order stays open and will be there again tomorrow.',
    );
    return '$_temp0';
  }

  @override
  String get closeCancelledBefore => 'Cancelled before the bill';

  @override
  String get orderOrdered => 'Ordered';

  @override
  String get orderNew => 'New';

  @override
  String orderRound(int round, String time) {
    return 'Round $round, $time';
  }

  @override
  String get orderPlace => 'Send order';

  @override
  String get orderPay => 'Pay';

  @override
  String orderLinePaid(int count) {
    return '$count paid';
  }

  @override
  String get orderNewEmpty => 'Nothing new yet';

  @override
  String get orderClearNew => 'Clear';

  @override
  String get orderNewCleared => 'New lines removed';

  @override
  String orderKitchenMissing(String name) {
    return 'A kitchen ticket for $name was not printed. Please check in the kitchen.';
  }

  @override
  String get orderKitchenPrint => 'Print';

  @override
  String get orderRoundReprint => 'Kitchen ticket again';

  @override
  String get orderReasonWrongEntry => 'Entered by mistake';

  @override
  String get orderReasonGuestDeclined => 'Guest no longer wants it';

  @override
  String get orderReasonSoldOut => 'Sold out';

  @override
  String get orderReasonComplaint => 'Complaint';

  @override
  String get orderReasonNotPaid => 'Not paid';

  @override
  String get orderCancelTitle => 'Cancel';

  @override
  String orderCancelOpenCount(int count) {
    return '$count open';
  }

  @override
  String get orderCancelQuantity => 'Quantity';

  @override
  String get orderCancelReason => 'Reason';

  @override
  String get orderCancelConfirm => 'Cancel';

  @override
  String get orderCancelAllOpen => 'Cancel everything open';

  @override
  String orderCancelAllQuestion(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Cancel all $count open items?',
      one: 'Cancel the open item?',
    );
    return '$_temp0 This cannot be undone.';
  }

  @override
  String orderCancelAllNew(int count, String lines) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lines under New are dropped too: $lines.',
      one: '1 line under New is dropped too: $lines.',
    );
    return '$_temp0';
  }

  @override
  String get orderCancelAllConfirm => 'Cancel all';

  @override
  String get orderCancelBack => 'Back';

  @override
  String get orderCancelChefOnly =>
      'Only the manager can cancel ordered items.';

  @override
  String get orderPayAll => 'All';

  @override
  String get orderPayAllHint => 'Everything open on one receipt';

  @override
  String get orderPaySplit => 'Split';

  @override
  String get orderPaySplitHint => 'Item by item on several receipts';

  @override
  String get orderSplitTitle => 'Split bill';

  @override
  String get orderSplitTable => 'At the table';

  @override
  String get orderSplitBill => 'This bill';

  @override
  String get orderSplitTakeAll => 'All';

  @override
  String get orderSplitContinue => 'Next';

  @override
  String get orderSplitBack => 'Back';

  @override
  String get orderSplitTableEmpty => 'Everything is on this bill.';

  @override
  String get orderSplitBillEmpty => 'Tap an item at the table to put it here.';

  @override
  String orderSplitRow(
    int quantity,
    String details,
    String amount,
    String column,
    String target,
  ) {
    return '$quantity times $details, $amount euros, $column, tap moves to $target';
  }

  @override
  String get orderPayBack => 'Back';

  @override
  String get orderPayNextBill => 'Next bill';

  @override
  String get orderPayDone => 'Done';

  @override
  String get orderPayChanged => 'This order has changed. Please choose again.';

  @override
  String unclearOrderUnreadable(String name) {
    return 'The receipt can no longer be rebuilt. Choose No: $name stays open and can be charged again. If the money arrived at SumUp, first refund it in the SumUp app.';
  }

  @override
  String unclearOrderEffectPaidPrint(String name) {
    return 'Kassa records the receipt as a card payment and prints it. The items of $name are then paid.';
  }

  @override
  String unclearOrderEffectPaid(String name) {
    return 'Kassa records the receipt as a card payment. The items of $name are then paid.';
  }

  @override
  String unclearOrderEffectOpen(String name) {
    return 'Kassa discards the payment. $name stays open and can be charged again; the current receipt stays as it is.';
  }

  @override
  String get orderInterim => 'Interim bill';

  @override
  String get orderMoveTable => 'Move table';

  @override
  String get orderOrderFirst => 'Send the order first.';

  @override
  String get orderNothingOpen => 'Nothing open.';

  @override
  String get orderInterimPrinting => 'Printing interim bill …';

  @override
  String get orderInterimPrinted => 'Interim bill printed.';

  @override
  String get orderInterimNotRecorded =>
      'The interim bill is printed but not in the log.';

  @override
  String get orderInterimFailed =>
      'The interim bill did not work. Please try again.';

  @override
  String get orderMoveNoFreeTable => 'No table is free.';

  @override
  String get bonsTabReceipts => 'Receipts';

  @override
  String get bonsTabOrders => 'Orders';

  @override
  String get bonsOrderOpen => 'open';

  @override
  String get bonsOrderPaid => 'paid';

  @override
  String get bonsOrderCancelled => 'cancelled';

  @override
  String get bonsOrdersNone => 'No orders yet today.';

  @override
  String get bonsOrderNothingSelected => 'Tap an order to see its log.';

  @override
  String get bonsLogOpened => 'Opened';

  @override
  String bonsLogRound(int round, String lines) {
    return 'Round $round: $lines';
  }

  @override
  String bonsLogCancelled(String lines, String reason) {
    return 'Cancelled: $lines, $reason';
  }

  @override
  String bonsLogInterim(String amount) {
    return 'Interim bill $amount';
  }

  @override
  String bonsLogMoved(String from, String to) {
    return '$from is now $to';
  }

  @override
  String bonsLogPaid(int number, String amount) {
    return 'Paid with receipt $number: $amount';
  }

  @override
  String bonsLogPaymentVoided(int number) {
    return 'Receipt $number voided';
  }

  @override
  String get bonsLogReopened => 'Reopened';

  @override
  String get bonsLogClosed => 'Closed';

  @override
  String get bonsLogOther => 'Other entry';

  @override
  String get bonsLogBack => 'Back to the log';

  @override
  String bonsVoidReopensAt(String name) {
    return 'The lines will then be open again at $name.';
  }

  @override
  String get bonsVoidReopensCounter =>
      'The lines will then be open again as an order at the counter.';

  @override
  String get kitchenStationBar => 'BAR';

  @override
  String get kitchenStationSchank => 'DRINKS COUNTER';

  @override
  String get kitchenStationGrill => 'GRILL';

  @override
  String get kitchenStationPizza => 'PIZZA';

  @override
  String get kitchenStationSushi => 'SUSHI';

  @override
  String get kitchenStationCold => 'COLD KITCHEN';

  @override
  String get kitchenStationDessert => 'DESSERT';

  @override
  String get kitchenStationKitchen2 => 'KITCHEN 2';

  @override
  String kitchenCourseHold(int number) {
    return 'COURSE $number: HOLD';
  }

  @override
  String get kitchenCall => 'FIRE';

  @override
  String kitchenCourse(int number) {
    return 'Course $number';
  }

  @override
  String get stationKitchen => 'Kitchen';

  @override
  String get stationBar => 'Bar';

  @override
  String get stationSchank => 'Drinks counter';

  @override
  String get stationGrill => 'Grill';

  @override
  String get stationPizza => 'Pizza';

  @override
  String get stationSushi => 'Sushi';

  @override
  String get stationCold => 'Cold kitchen';

  @override
  String get stationDessert => 'Dessert';

  @override
  String get stationKitchen2 => 'Kitchen 2';

  @override
  String stationSlipMissing(String station) {
    return 'Kitchen ticket missing: $station';
  }

  @override
  String stationNotPrinted(String stations) {
    return 'Kitchen ticket not printed: $stations';
  }

  @override
  String stationSlipMissingHint(String name, String station) {
    return 'A kitchen ticket for $name was not printed. Please check at station $station.';
  }

  @override
  String get stationAdd => 'Another station';

  @override
  String get stationSheetTitle => 'Station';

  @override
  String get stationPrints => 'Prints';

  @override
  String get stationOwnPrinter => 'Own printer';

  @override
  String get stationNoPrinter =>
      'No printer set up. No kitchen ticket will print from this station.';

  @override
  String get stationRemove => 'Remove station';

  @override
  String stationRemoveQuestion(String name) {
    return 'Remove station $name? Its categories go back to the kitchen. Kitchen tickets of this station that are still missing will be hidden.';
  }

  @override
  String get stationRemoveConfirm => 'Remove';

  @override
  String get stationRemoveBack => 'Back';

  @override
  String stationRemoveBlocked(int count) {
    return 'This only works when no order is open. Open: $count.';
  }

  @override
  String get stationNone => 'No ticket';

  @override
  String get stationCategories => 'Station per category';

  @override
  String get courseSetting => 'Courses';

  @override
  String get courseSettingHelp =>
      'Order starter and main course together. The kitchen waits until you fire the course.';

  @override
  String courseBlocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'A course is still on hold on $count orders. Fire it first.',
      one: 'A course is still on hold on 1 order. Fire it first.',
    );
    return '$_temp0';
  }

  @override
  String get courseNext => 'Next course';

  @override
  String courseNumber(int n) {
    return 'Course $n';
  }

  @override
  String courseWaitingMark(int n) {
    return 'on hold · Course $n';
  }

  @override
  String get courseRemove => 'Remove divider';

  @override
  String courseCall(int n) {
    return 'Fire course $n';
  }

  @override
  String courseWaiting(int n) {
    return 'Course $n on hold';
  }

  @override
  String courseCalledLog(int n) {
    return 'Course $n fired';
  }

  @override
  String get courseCallFailed => 'The call was not saved. Please try again.';

  @override
  String get soldOutToday => 'Sold out today';

  @override
  String get soldOutBack => 'Back again';

  @override
  String get soldOutLabel => 'Sold out';

  @override
  String get soldOutLockToday => 'Block for today';

  @override
  String soldOutCloseHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items are sold out today and back tomorrow.',
      one: '$count item is sold out today and back tomorrow.',
    );
    return '$_temp0';
  }

  @override
  String get soldOutLockFailed => 'Cancelled. The item is not blocked.';

  @override
  String openOrdersNotice(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count orders are open',
      one: '$count order is open',
    );
    return '$_temp0';
  }

  @override
  String get openOrdersOpen => 'Open';

  @override
  String get openOrdersBack => 'Back to register';

  @override
  String orderDoneToast(String name) {
    return '$name is done.';
  }

  @override
  String get roomSectionTitle => 'Rooms';

  @override
  String get roomEmptyHint => 'Several rooms? Add the first one.';

  @override
  String get roomAdd => 'Add room';

  @override
  String get roomSheetTitle => 'Room';

  @override
  String get roomFirstTable => 'First table';

  @override
  String get roomCount => 'Count';

  @override
  String roomRange(int first, int last) {
    return 'Tables $first to $last';
  }

  @override
  String roomRangeOne(int number) {
    return 'Table $number';
  }

  @override
  String get roomRemove => 'Remove room';

  @override
  String roomRemoveQuestion(String name) {
    return 'Remove room $name?';
  }

  @override
  String get roomRemoveConfirm => 'Remove';

  @override
  String get roomRemoveBack => 'Back';

  @override
  String roomRemoveBlocked(int count) {
    return 'This only works when no order is open in this room. Open: $count.';
  }

  @override
  String get roomTablesHint => 'The tables are set up in the rooms.';

  @override
  String get roomNameLokal => 'Dining room';

  @override
  String get roomNameGastgarten => 'Garden';

  @override
  String get roomNameTerrasse => 'Terrace';

  @override
  String get roomNameBar => 'Bar';

  @override
  String get roomNameSaal => 'Hall';

  @override
  String get roomNameStueberl => 'Parlour';

  @override
  String get roomNameWintergarten => 'Conservatory';

  @override
  String get roomNameOben => 'Upstairs';

  @override
  String get roomNameKeller => 'Cellar';

  @override
  String get roomNameNebenraum => 'Side room';

  @override
  String roomTabBusy(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tables occupied',
      one: '1 table occupied',
    );
    return '$name, $_temp0';
  }

  @override
  String get planArrange => 'Arrange';

  @override
  String get planArrangeDone => 'Done';

  @override
  String get planArrangeHint => 'Tap a table, then tap its place.';

  @override
  String get planNoSpace => 'There is no space here.';

  @override
  String get planShapeSquare => 'Square';

  @override
  String get planShapeRound => 'Round';

  @override
  String get planShapeWide => 'Wide';

  @override
  String get planShapeTall => 'Tall';

  @override
  String get planTakeOut => 'Take off the plan';

  @override
  String get planSelected => 'selected';

  @override
  String planCell(int column, int row) {
    return 'Column $column, row $row';
  }

  @override
  String get allergenRowLabel => 'Allergens';

  @override
  String get allergenNotRecorded => 'Not recorded';

  @override
  String get allergenNone => 'None';

  @override
  String get allergenSave => 'Save';

  @override
  String get allergenSaveNone => 'Save: no allergens';

  @override
  String get allergenReset => 'Set back to not recorded';

  @override
  String get allergenResetQuestion =>
      'Delete the recorded allergens? The item will then be back to “Not recorded”.';

  @override
  String get allergenResetBack => 'Back';

  @override
  String get allergenResetConfirm => 'Delete';

  @override
  String get allergenBack => 'Back';

  @override
  String get allergenNameA => 'Cereals containing gluten';

  @override
  String get allergenNameB => 'Crustaceans';

  @override
  String get allergenNameC => 'Egg';

  @override
  String get allergenNameD => 'Fish';

  @override
  String get allergenNameE => 'Peanut';

  @override
  String get allergenNameF => 'Soy';

  @override
  String get allergenNameG => 'Milk or lactose';

  @override
  String get allergenNameH => 'Tree nuts';

  @override
  String get allergenNameL => 'Celery';

  @override
  String get allergenNameM => 'Mustard';

  @override
  String get allergenNameN => 'Sesame';

  @override
  String get allergenNameO => 'Sulphites';

  @override
  String get allergenNameP => 'Lupin';

  @override
  String get allergenNameR => 'Molluscs';

  @override
  String get allergenPrint => 'Print allergen list';

  @override
  String get allergenPrinted => 'Allergen list printed.';

  @override
  String get allergenSoldOutNone =>
      'None of the 14 main allergens (according to the menu)';

  @override
  String get allergenSoldOutUnknown => 'Allergens not recorded';

  @override
  String get stationPrinterSearch => 'Search for printers';

  @override
  String get handOverTable => 'Hand over table';

  @override
  String get handOverCounter => 'Hand over order';

  @override
  String get handOverLocked => 'Card payment pending.';

  @override
  String get handOverChef => 'Manager rights';

  @override
  String handOverDone(String name, String to) {
    return '$name now belongs to $to.';
  }

  @override
  String get handOverFailed => 'That did not work. Please take another look.';

  @override
  String orderLogHandedOver(String from, String to) {
    return 'Handed over from $from to $to';
  }

  @override
  String get staffCardTitle => 'Staff';

  @override
  String get staffCardAccess => 'Who may open an occupied table?';

  @override
  String get staffCardAccessOwn => 'Only the person in charge';

  @override
  String get staffCardLogout => 'Log out after every order';

  @override
  String get staffCardLogoutHelp =>
      'After ordering and after taking payment, the register asks for the PIN again.';

  @override
  String get staffCardTipPayout => 'Card tips are paid out in cash';

  @override
  String get staffCardTipPayoutHelp =>
      'The settlement then deducts them from “Cash to hand in”.';

  @override
  String tablesNotYours(String name, String owner) {
    return '$name belongs to $owner.';
  }

  @override
  String get tablesFilterAll => 'All';

  @override
  String get tablesFilterMine => 'Mine';

  @override
  String get settlementTitle => 'Settlement';

  @override
  String get settlementMine => 'My settlement';

  @override
  String get settlementTotal => 'Total';

  @override
  String get settlementCardTip => 'Card tips';

  @override
  String get settlementOpen => 'Still open';

  @override
  String settlementOpenTables(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tables',
      one: '1 table',
    );
    return '$_temp0';
  }

  @override
  String get settlementHandOverAll => 'Hand over all';

  @override
  String get settlementPrinted => 'Settlement printed.';

  @override
  String get settlementCashDue => 'Cash to hand in';

  @override
  String settlementTipOwed(String amount) {
    return 'You still get $amount in tips.';
  }

  @override
  String settlementTipOwedFor(String name, String amount) {
    return '$name still gets $amount in tips.';
  }

  @override
  String get settlementStaffToday => 'Staff today';

  @override
  String handOverAllDone(int count, String to) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tables now belong',
      one: '1 table now belongs',
    );
    return '$_temp0 to $to.';
  }

  @override
  String handOverAllSkipped(int n) {
    return '$n not handed over: card payment pending.';
  }

  @override
  String get setupHandheld => 'Connect as handheld';

  @override
  String get setupHandheldHint => 'With the code from the register';

  @override
  String get handheldScanHint =>
      'Scan the code at the register: Settings, Handhelds, Connect handheld.';

  @override
  String get handheldBack => 'Back';

  @override
  String get handheldConnecting => 'Connecting …';

  @override
  String handheldPaired(String name, int number) {
    return 'Connected to $name. This device is Handheld $number.';
  }

  @override
  String get handheldUnreachable =>
      'The register can\'t be reached on this Wi-Fi.';

  @override
  String get handheldCodeExpired =>
      'This code is no longer valid. Show a new code at the register.';

  @override
  String handheldNeedsVersion(String version) {
    return 'This handheld needs version $version.';
  }

  @override
  String get handheldCameraDenied => 'Kassa is not allowed to use the camera.';

  @override
  String get handheldCameraRetry => 'Try again';

  @override
  String get handheldScanAgain => 'Scan again';

  @override
  String handheldNumber(int number) {
    return 'Handheld $number';
  }

  @override
  String linkOnline(String name) {
    return 'Connected to $name';
  }

  @override
  String get linkConnecting => 'Connecting …';

  @override
  String get linkOffline => 'No connection to the register';

  @override
  String get handheldCardTitle => 'Handhelds';

  @override
  String get handheldCardHelp =>
      'Waiters order at the table with a phone. The register must stay on.';

  @override
  String get handheldCardPair => 'Connect handheld';

  @override
  String get handheldCardConnected => 'connected';

  @override
  String handheldCardLastSeen(String time) {
    return 'last seen at $time';
  }

  @override
  String get handheldCardNeverSeen => 'not connected';

  @override
  String get handheldCardListenError =>
      'The register cannot listen on the Wi-Fi. Handhelds are not connecting right now.';

  @override
  String get handheldCardRemove => 'Remove';

  @override
  String handheldCardRemoved(int number) {
    return 'Handheld $number removed.';
  }

  @override
  String handheldCardNowConnected(int number) {
    return 'Handheld $number is connected.';
  }

  @override
  String get handheldPairHint =>
      'On the handheld, open Kassa, tap “Connect as handheld” and scan this code.';

  @override
  String get handheldPairValid =>
      'The code is valid for five minutes and for one device.';

  @override
  String get handheldPairClose => 'Close';

  @override
  String get handheldPairNoWifi => 'The register is not on any Wi-Fi.';

  @override
  String get handheldPairExpired => 'The code has expired.';

  @override
  String get handheldPairNewCode => 'New code';

  @override
  String get handheldPairFailed => 'The code could not be created.';

  @override
  String get handheldPairQr => 'QR code for connecting a handheld';

  @override
  String handheldPinPaused(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Too many wrong PINs. $n seconds left.',
      one: 'Too many wrong PINs. 1 second left.',
    );
    return '$_temp0';
  }

  @override
  String get handheldLogout => 'Log out';

  @override
  String get handheldCounterNew => 'Order at the counter';

  @override
  String handheldSlipMissing(String name) {
    return 'Kitchen ticket missing: $name';
  }

  @override
  String handheldNewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items under New',
      one: '1 item under New',
    );
    return '$_temp0';
  }

  @override
  String get handheldTabMenu => 'Menu';

  @override
  String handheldTabOrdered(int count) {
    return 'Ordered ($count)';
  }

  @override
  String get handheldSending => 'Sending …';

  @override
  String handheldPlaced(String name) {
    return '$name: ordered.';
  }

  @override
  String get handheldRefusedMenuChanged =>
      'The menu has changed. Please check and send the order again.';

  @override
  String handheldRefusedSoldOut(String names) {
    return 'Sold out: $names.';
  }

  @override
  String handheldRefusedNotOnMenu(String names) {
    return 'No longer on the menu: $names.';
  }

  @override
  String handheldRefusedLocked(String name) {
    return 'A card payment is in progress at $name.';
  }

  @override
  String get handheldRefusedChanged => 'The table has changed.';

  @override
  String get handheldRefusedFailed =>
      'The register could not save this. Please try again.';

  @override
  String get handheldRefusedNotAllowed => 'This is not allowed.';

  @override
  String get handheldRefusedNoPrinter =>
      'No receipt printer is set up at the register.';

  @override
  String get handheldRefusedNothing => 'There is nothing under New.';

  @override
  String handheldLineRemoved(String name) {
    return '$name removed.';
  }

  @override
  String handheldRefusedTableTaken(String name) {
    return '$name is occupied.';
  }

  @override
  String get handheldNoAnswer =>
      'No answer from the register. The screen shows what applies.';

  @override
  String handheldInterimSent(String name) {
    return 'Interim bill for $name is printing at the register.';
  }

  @override
  String handheldInterimFailed(String name) {
    return 'Interim bill for $name was not printed.';
  }

  @override
  String get handheldOrderedEmpty => 'Nothing ordered yet.';

  @override
  String handheldStaleAt(String time) {
    return 'As of $time';
  }

  @override
  String get handheldPlaceWaiting =>
      'Not in the kitchen yet. Waiting for the register …';

  @override
  String get handheldInDoubt =>
      'Whether the order arrived will show as soon as the register answers.';

  @override
  String handheldNotPlacedYet(String name) {
    return '$name is not ordered yet. Please tap Send order again.';
  }

  @override
  String handheldCheckIfPlaced(String name) {
    return 'Please check at the register whether $name is ordered.';
  }

  @override
  String get handheldNotFound =>
      'Register not found. Is the register on and on the same Wi-Fi?';

  @override
  String get handheldSearchAgain => 'Search again';

  @override
  String get handheldRescan => 'Scan again';

  @override
  String get handheldRemoved =>
      'This handheld is no longer signed in at the register.';

  @override
  String get handheldTryAgain => 'Try again';

  @override
  String get handheldSignInAgain => 'Please log in again.';

  @override
  String get handheldRefusedCounting =>
      'The register is closing the day. Please wait a moment.';

  @override
  String get handheldPayAtRegister => 'Please take payment at the register.';

  @override
  String get handheldPayTooLittle => 'Given is less than the amount due.';

  @override
  String get handheldPayOpen => 'Open';

  @override
  String handheldSplitCount(int chosen, int open) {
    return '$chosen of $open';
  }

  @override
  String handheldSplitSum(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return 'This bill: $_temp0';
  }

  @override
  String get handheldSplitLess => 'One item back';

  @override
  String get handheldPayBooking => 'Booking …';

  @override
  String get handheldPayWaiting => 'Waiting for the register …';

  @override
  String get handheldCardAtRegister => 'Card at the register, please.';

  @override
  String get handheldPaidPrinting => 'The receipt is printing at the register.';

  @override
  String get handheldPaidOfflinePrinting =>
      'No internet. The receipt is printing at the register.';

  @override
  String get handheldPaidPrintAtRegister =>
      'Please print the receipt at the register.';

  @override
  String get handheldPayNotStored =>
      'This handheld could not save the payment. Please take payment at the register.';

  @override
  String get handheldPaidScan => 'The guest scans the code.';

  @override
  String handheldPaidTitle(String name, int number) {
    return '$name · Receipt $number';
  }

  @override
  String handheldPaidDone(String name) {
    return '$name: paid.';
  }

  @override
  String get handheldPayInDoubt =>
      'Whether the payment was booked will show as soon as the register answers.';

  @override
  String handheldPayLineSent(String name) {
    return '$name: Whether the payment was booked will show as soon as the register answers.';
  }

  @override
  String handheldPayLinePaid(String name, String change) {
    return '$name: paid. Change $change';
  }

  @override
  String handheldPayLineNotPaid(String name) {
    return '$name is not paid yet. Please tap Complete again.';
  }

  @override
  String handheldPayLineCheck(String name) {
    return 'Please check at the register whether $name is paid.';
  }

  @override
  String get handheldPayLineShow => 'Show receipt';

  @override
  String get handheldPayLineOk => 'Got it';

  @override
  String handheldPayLineMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+ $count more',
    );
    return '$_temp0';
  }

  @override
  String get handheldSettlementReload => 'Reload';

  @override
  String get handheldSettlementNoAnswer => 'No answer from the register.';

  @override
  String get handheldSettlementPrinting =>
      'The settlement is printing at the register.';

  @override
  String settingsVersionImbiss(String version) {
    return 'Kassa Imbiss version $version';
  }

  @override
  String settingsVersionGastro(String version) {
    return 'Kassa Gastro version $version';
  }

  @override
  String get stockTitle => 'Stock';

  @override
  String get stockViewStock => 'On hand';

  @override
  String get stockViewShopping => 'Restock';

  @override
  String stockViewShoppingCount(int count) {
    return 'Restock ($count)';
  }

  @override
  String get stockViewRecipes => 'Recipes';

  @override
  String get stockNew => 'New stock item';

  @override
  String get stockNewTitle => 'Name of the item';

  @override
  String get stockNext => 'Next';

  @override
  String get stockUnitTitle => 'Unit';

  @override
  String get stockUnitQuestion => 'How is this item counted?';

  @override
  String get stockUnitPiece => 'Pieces';

  @override
  String get stockUnitPieceHelp => 'Flatbread, cans, bottles';

  @override
  String get stockUnitKg => 'Kilograms';

  @override
  String get stockUnitKgHelp => 'Meat, salad, rice (recipe in g)';

  @override
  String get stockUnitLiter => 'Litres';

  @override
  String get stockUnitLiterHelp => 'Sauce, oil (recipe in ml)';

  @override
  String get stockSymbolPiece => 'pcs';

  @override
  String get stockEmptyTitle => 'No stock items yet';

  @override
  String get stockEmptyBody =>
      'Add ingredients and drinks. Every sale then takes them off by recipe.';

  @override
  String get stockStatusEmpty => 'Out';

  @override
  String get stockStatusLow => 'Low';

  @override
  String get stockDelivery => 'Delivery';

  @override
  String get stockCounted => 'Counted';

  @override
  String get stockWaste => 'Thrown away';

  @override
  String get stockEntryDelivery => 'How much came in?';

  @override
  String get stockEntryCount => 'How much is there?';

  @override
  String get stockEntryWaste => 'How much is gone?';

  @override
  String stockCountHelp(String amount) {
    return 'So far: $amount';
  }

  @override
  String get stockMin => 'Minimum';

  @override
  String get stockMinHelp => 'Below this, the item goes on the shopping list.';

  @override
  String get stockTarget => 'Fill up to';

  @override
  String get stockTargetHelp =>
      'How much there should be after shopping. If empty: twice the minimum.';

  @override
  String get stockPack => 'Pack size';

  @override
  String get stockPackHelp =>
      'How much is in one crate or pack. The shopping list rounds up to whole packs.';

  @override
  String get stockNotSet => 'Not set';

  @override
  String get stockUnitLocked =>
      'The unit can no longer be changed after the first booking.';

  @override
  String get stockUsedIn => 'Used in';

  @override
  String get stockUsedNowhere => 'Not in any recipe yet.';

  @override
  String get stockRemove => 'Remove item';

  @override
  String stockRemoved(String name) {
    return '$name removed.';
  }

  @override
  String get stockRename => 'Rename';

  @override
  String stockDeliveredToast(String name, String amount) {
    return '$name: $amount delivered.';
  }

  @override
  String stockCountedToast(String name, String amount) {
    return '$name: counted $amount.';
  }

  @override
  String stockWasteToast(String name, String amount) {
    return '$name: $amount thrown away.';
  }

  @override
  String get stockShoppingEmpty => 'Everything is in stock.';

  @override
  String get stockShoppingEmptyBody => 'Nothing is below its minimum.';

  @override
  String stockShoppingStock(String amount) {
    return 'On hand $amount';
  }

  @override
  String stockShoppingBuy(String amount) {
    return 'Buy: $amount';
  }

  @override
  String get stockShoppingNoAmount => 'Set an amount';

  @override
  String get stockDelivered => 'Delivered';

  @override
  String get stockPrint => 'Print shopping list';

  @override
  String get stockPrinted => 'Shopping list printed.';

  @override
  String get stockRecipeOptions => 'Options';

  @override
  String get stockRecipeNone => 'No recipe';

  @override
  String get stockRecipeNothing => 'Nothing here';

  @override
  String get stockRecipeNothingBody => 'Add items in the Items area.';

  @override
  String get stockCountSelf => 'Counts itself';

  @override
  String get stockCountSelfHelp => 'For drinks: each one sold takes 1 off.';

  @override
  String stockCountSelfCategory(int count) {
    return 'Whole category counts itself ($count)';
  }

  @override
  String stockCountSelfDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count stock items added.',
      one: '1 stock item added.',
    );
    return '$_temp0';
  }

  @override
  String get stockRecipeItemHint => 'Taken off with every sale.';

  @override
  String get stockRecipeOptionHint => 'Taken off when this option is chosen.';

  @override
  String get stockAddIngredient => 'Add ingredient';

  @override
  String get stockPickTitle => 'Which item?';

  @override
  String get stockPickEmpty => 'All items are already in the recipe.';

  @override
  String stockEntryRecipe(String name) {
    return 'Amount per portion of $name';
  }

  @override
  String stockIngredientRemove(String name) {
    return 'Remove $name';
  }

  @override
  String stockIngredientRemoved(String name) {
    return '$name removed from the recipe.';
  }
}
