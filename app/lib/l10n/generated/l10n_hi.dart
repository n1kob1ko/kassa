// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'l10n.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class L10nHi extends L10n {
  L10nHi([String locale = 'hi']) : super(locale);

  @override
  String get languageSectionTitle => 'भाषा';

  @override
  String get languageSheetTitle => 'भाषा';

  @override
  String get languageChangeLabel => 'भाषा बदलें';

  @override
  String get loginTitle => 'PIN डालें';

  @override
  String get loginHint => 'हर व्यक्ति का अपना PIN है';

  @override
  String get loginWrongPin => 'यह PIN Kassa में दर्ज नहीं है।';

  @override
  String get loginFailed => 'यह नहीं हो पाया। कृपया फिर से कोशिश करें।';

  @override
  String loginDigitsEntered(int filled) {
    return '4 में से $filled अंक डाले गए';
  }

  @override
  String get shellTabKassa => 'बिलिंग';

  @override
  String get shellTabBons => 'बिल';

  @override
  String get shellTabOverview => 'सारांश';

  @override
  String get shellTabItems => 'आइटम';

  @override
  String get shellTabClose => 'क्लोज़िंग';

  @override
  String get shellOffline => 'इंटरनेट नहीं है। कैश बिक्री चालू है।';

  @override
  String shellSwitchStaff(String name) {
    return 'स्टाफ बदलें, लॉग इन: $name';
  }

  @override
  String get shellSettings => 'सेटिंग्स';

  @override
  String get uiUndo => 'वापस लें';

  @override
  String get uiKeypadComma => 'कॉमा';

  @override
  String get uiKeypadDot => 'डॉट';

  @override
  String get uiKeypadDelete => 'आखिरी अंक मिटाएँ';

  @override
  String get uiReceiptQr => 'बिल का QR कोड';

  @override
  String get uiListSeparator => ', ';

  @override
  String kassaItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count आइटम',
      one: '$count आइटम',
    );
    return '$_temp0';
  }

  @override
  String kassaCategoryLabel(String name, String items) {
    return '$name, $items';
  }

  @override
  String get kassaFavorites => 'पसंदीदा';

  @override
  String get kassaWithImages => 'फ़ोटो के साथ';

  @override
  String get kassaCompact => 'कॉम्पैक्ट';

  @override
  String get kassaPlusDeposit => '+ डिपॉज़िट';

  @override
  String get kassaNotForSale => 'बिक्री बंद';

  @override
  String kassaOnReceipt(int count) {
    return 'बिल पर $count';
  }

  @override
  String get kassaTagVegan => 'वीगन';

  @override
  String get kassaTagSpicy => 'तीखा';

  @override
  String kassaOneLess(String name) {
    return 'एक कम: $name';
  }

  @override
  String kassaOneMore(String name) {
    return 'एक और: $name';
  }

  @override
  String get kassaReceipt => 'बिल';

  @override
  String get kassaClearCart => 'बिल खाली करें';

  @override
  String get kassaCartCleared => 'बिल खाली किया गया';

  @override
  String get kassaEmptyTitle => 'बिल में अभी कुछ नहीं';

  @override
  String get kassaEmptyHint =>
      'किसी आइटम पर टैप करें। हर टैप पर वह एक बार बिल में जुड़ता है।';

  @override
  String get kassaTotal => 'कुल';

  @override
  String kassaDepositIncluded(String amount) {
    return 'इसमें डिपॉज़िट $amount';
  }

  @override
  String kassaTaxIncluded(String amount) {
    return '$amount टैक्स सहित';
  }

  @override
  String get kassaCash => 'कैश';

  @override
  String get kassaCard => 'कार्ड';

  @override
  String get kassaCardNotSetUp => 'सेट नहीं है';

  @override
  String get kassaCardLoggedOut => 'लॉग इन नहीं है';

  @override
  String get kassaCardNoInternet => 'इंटरनेट नहीं है';

  @override
  String kassaCardFrom(String amount) {
    return '$amount से';
  }

  @override
  String get kassaCancel => 'कैंसल';

  @override
  String get kassaAddToReceipt => 'बिल में जोड़ें';

  @override
  String kassaStillToChoose(String groups) {
    return 'अभी चुनें: $groups';
  }

  @override
  String get kassaPickOne => 'एक चुनें';

  @override
  String get kassaAtMostOne => 'ज़्यादा से ज़्यादा एक';

  @override
  String kassaAtLeast(int min) {
    return 'कम से कम $min';
  }

  @override
  String kassaUpTo(int max) {
    return '$max तक';
  }

  @override
  String get kassaPleaseChoose => 'कृपया चुनें';

  @override
  String kassaChosenCount(int count) {
    return '$count चुने गए';
  }

  @override
  String kassaOptionChosen(String name) {
    return '$name, चुना गया';
  }

  @override
  String get kassaPayCashTitle => 'कैश पेमेंट';

  @override
  String get kassaBackToReceipt => 'बिल पर वापस';

  @override
  String get kassaAmountDue => 'देय राशि';

  @override
  String get kassaGiven => 'मिले';

  @override
  String get kassaExact => 'सही रकम';

  @override
  String get kassaOtherAmount => 'दूसरी रकम';

  @override
  String get kassaShowSuggestions => 'सुझाव दिखाएँ';

  @override
  String get kassaStillMissing => 'अभी बाकी';

  @override
  String get kassaChange => 'वापसी';

  @override
  String get kassaSaveFailed => 'बिल सेव नहीं हो सका। कृपया फिर से करें।';

  @override
  String get kassaFinish => 'पूरा करें';

  @override
  String get kassaFinishAndPrint => 'पूरा करें और बिल प्रिंट करें';

  @override
  String get kassaWaitingForCard => 'कार्ड का इंतज़ार';

  @override
  String get kassaCardHint => 'ग्राहक कार्ड या फ़ोन मशीन पर लगाएँ।';

  @override
  String get kassaPaid => 'पेमेंट हो गया';

  @override
  String kassaReceiptNumber(int number) {
    return 'बिल नं. $number';
  }

  @override
  String get kassaPaidExact => 'सही रकम मिली';

  @override
  String get kassaGiveChange => 'पैसे वापस दें';

  @override
  String get kassaGiveChangeFromDrawer => 'ड्रॉअर से पैसे वापस दें';

  @override
  String get kassaPaidByCard => 'कार्ड से पेमेंट हुआ';

  @override
  String get kassaNextCustomer => 'अगला ग्राहक';

  @override
  String get kassaPrinting => 'बिल प्रिंट हो रहा है …';

  @override
  String get kassaPrinted => 'बिल प्रिंट हुआ';

  @override
  String get kassaPrintAgain => 'फिर से प्रिंट करें';

  @override
  String get cardAlreadyRunning => 'एक कार्ड पेमेंट पहले से चल रहा है।';

  @override
  String get cardEmptyReceipt => 'बिल खाली है।';

  @override
  String cardMinimum(String amount) {
    return 'कार्ड पेमेंट $amount से ही होता है।';
  }

  @override
  String get cardNotStarted => 'कार्ड पेमेंट शुरू नहीं हो सका।';

  @override
  String get cardDeclined => 'कार्ड पेमेंट पूरा नहीं हुआ।';

  @override
  String get cardCancelled => 'कार्ड पेमेंट कैंसल हुआ।';

  @override
  String get cardNoInternet =>
      'इंटरनेट नहीं है। अभी कार्ड पेमेंट नहीं हो सकता।';

  @override
  String get cardNotLoggedIn =>
      'SumUp में लॉग इन नहीं है। कृपया सेटिंग्स में लॉग इन करें।';

  @override
  String get cardNoReader =>
      'कोई कार्ड रीडर जुड़ा नहीं है। कृपया सेटिंग्स में जोड़ें।';

  @override
  String get cardPermission => 'Kassa को ब्लूटूथ और लोकेशन की अनुमति चाहिए।';

  @override
  String get cardFailed => 'कार्ड पेमेंट नहीं हो पाया।';

  @override
  String cardFailedDetail(String detail) {
    return 'कार्ड पेमेंट नहीं हो पाया। ($detail)';
  }

  @override
  String get printNotSetUp => 'कोई बिल प्रिंटर सेट नहीं है।';

  @override
  String get printUnreachable =>
      'प्रिंटर तैयार नहीं है। क्या वह चालू और जुड़ा हुआ है?';

  @override
  String get printNoPermission =>
      'Kassa को प्रिंटर इस्तेमाल करने की अनुमति नहीं है। कृपया अनुमति दें।';

  @override
  String get printPaperOut => 'प्रिंटर तैयार नहीं है। पेपर खत्म हो गया है।';

  @override
  String get printCoverOpen => 'प्रिंटर तैयार नहीं है। ढक्कन खुला है।';

  @override
  String get printTimeout => 'प्रिंटर तैयार नहीं है। वह जवाब नहीं दे रहा।';

  @override
  String outageTitle(String since) {
    return '$since से सिग्नेचर बंद है';
  }

  @override
  String get outageSellOn => 'बिक्री पहले की तरह जारी रखें।';

  @override
  String get outageKeepsWorking => 'Kassa चालू रहेगी। कृपया मैनेजर को बताएँ।';

  @override
  String get outageRejected =>
      'A-Trust ने लॉग इन जानकारी अस्वीकार कर दी। कृपया मैनेजर को बुलाएँ।';

  @override
  String get outageNotYet => 'अभी भी नहीं चल रहा।';

  @override
  String get outageBack => 'सिग्नेचर फिर से चल रहा है।';

  @override
  String get outageRetry => 'फिर से जाँचें';

  @override
  String get outageRepin => 'PIN फिर से डालें';

  @override
  String get unclearTitle => 'क्या यह कार्ड पेमेंट सफल हुआ?';

  @override
  String unclearStarted(String time, String name) {
    return '$time बजे $name ने शुरू किया';
  }

  @override
  String unclearMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'और $count',
      one: 'और $count',
    );
    return '$_temp0';
  }

  @override
  String unclearNoAnswer(String amount, String time) {
    return 'Kassa को SumUp से कोई जवाब नहीं मिला। SumUp ऐप में Sales (बिक्री) में देखें कि $time बजे $amount आए या नहीं।';
  }

  @override
  String get unclearUnreadable =>
      'मेनू बदल गया है, इसलिए यह बिल दोबारा नहीं बन सकता। “नहीं” चुनें। अगर पैसे SumUp में आ गए हैं, तो SumUp ऐप में रिफ़ंड करें और फिर से पेमेंट लें।';

  @override
  String get unclearFailed => 'यह नहीं हो पाया। कृपया फिर से करें।';

  @override
  String get unclearYes => 'हाँ, पैसे आ गए';

  @override
  String get unclearNo => 'नहीं, पैसे नहीं आए';

  @override
  String get unclearEffectPaidPrint =>
      'Kassa बिल को कार्ड पेमेंट के रूप में दर्ज करके प्रिंट करेगी।';

  @override
  String get unclearEffectPaid =>
      'Kassa बिल को कार्ड पेमेंट के रूप में दर्ज करेगी।';

  @override
  String get unclearEffectRestore =>
      'Kassa पेमेंट हटा देगी और आइटम फिर से बिल में डाल देगी।';

  @override
  String get unclearEffectDiscard =>
      'Kassa पेमेंट हटा देगी। बिलिंग में अभी का बिल वैसा ही रहेगा।';

  @override
  String get unclearConfirm => 'पुष्टि करें';

  @override
  String get unclearBack => 'वापस';

  @override
  String get dateMonthJanuary => 'जनवरी';

  @override
  String get dateMonthFebruary => 'फ़रवरी';

  @override
  String get dateMonthMarch => 'मार्च';

  @override
  String get dateMonthApril => 'अप्रैल';

  @override
  String get dateMonthMay => 'मई';

  @override
  String get dateMonthJune => 'जून';

  @override
  String get dateMonthJuly => 'जुलाई';

  @override
  String get dateMonthAugust => 'अगस्त';

  @override
  String get dateMonthSeptember => 'सितंबर';

  @override
  String get dateMonthOctober => 'अक्टूबर';

  @override
  String get dateMonthNovember => 'नवंबर';

  @override
  String get dateMonthDecember => 'दिसंबर';

  @override
  String get dateWeekdayMonday => 'सोमवार';

  @override
  String get dateWeekdayTuesday => 'मंगलवार';

  @override
  String get dateWeekdayWednesday => 'बुधवार';

  @override
  String get dateWeekdayThursday => 'गुरुवार';

  @override
  String get dateWeekdayFriday => 'शुक्रवार';

  @override
  String get dateWeekdaySaturday => 'शनिवार';

  @override
  String get dateWeekdaySunday => 'रविवार';

  @override
  String get dateWeekdayShortMonday => 'सोम';

  @override
  String get dateWeekdayShortTuesday => 'मंगल';

  @override
  String get dateWeekdayShortWednesday => 'बुध';

  @override
  String get dateWeekdayShortThursday => 'गुरु';

  @override
  String get dateWeekdayShortFriday => 'शुक्र';

  @override
  String get dateWeekdayShortSaturday => 'शनि';

  @override
  String get dateWeekdayShortSunday => 'रवि';

  @override
  String dateWeekdayDayMonth(String weekday, int day, String month) {
    return '$weekday, $day $month';
  }

  @override
  String get bonsTitle => 'बिल';

  @override
  String bonsToday(String day) {
    return 'आज, $day';
  }

  @override
  String bonsDayLabel(String weekday, int day, String month) {
    return '$weekday, $day $month';
  }

  @override
  String get bonsChooseDay => 'दिन चुनें';

  @override
  String get bonsNoneThatDay => 'इस दिन कोई बिल नहीं है।';

  @override
  String get bonsNoneToday => 'आज अभी तक कोई बिल नहीं है।';

  @override
  String get bonsNoneForFilter => 'इस फ़िल्टर में कोई बिल नहीं है।';

  @override
  String get bonsFilterAll => 'सभी';

  @override
  String get bonsCash => 'कैश';

  @override
  String get bonsCard => 'कार्ड';

  @override
  String get bonsCashAndCard => 'कैश + कार्ड';

  @override
  String get bonsVoided => 'रद्द';

  @override
  String get bonsVoidReceipt => 'रद्द बिल';

  @override
  String get bonsKindStart => 'शुरुआती बिल';

  @override
  String get bonsKindMonth => 'मासिक बिल';

  @override
  String get bonsKindYear => 'वार्षिक बिल';

  @override
  String get bonsKindZero => 'शून्य बिल';

  @override
  String get bonsKindCollective => 'सामूहिक बिल';

  @override
  String get bonsKindClosing => 'अंतिम बिल';

  @override
  String bonsNumberShort(int number) {
    return 'नं. $number';
  }

  @override
  String get bonsPrint => 'प्रिंट करें';

  @override
  String get bonsVoid => 'रद्द करें';

  @override
  String get bonsNothingSelected => 'देखने के लिए किसी बिल पर टैप करें।';

  @override
  String bonsTime(String time) {
    return '$time बजे';
  }

  @override
  String get bonsDeposit => 'डिपॉज़िट';

  @override
  String bonsTaxRate(int percent) {
    return '$percent % टैक्स';
  }

  @override
  String get bonsPayment => 'पेमेंट';

  @override
  String bonsVoidOf(String number) {
    return 'बिल नं. $number का रद्द बिल';
  }

  @override
  String bonsVoidedBy(String name) {
    return '$name ने रद्द किया';
  }

  @override
  String bonsCreatedBy(String name) {
    return '$name ने बनाया';
  }

  @override
  String bonsRungUpBy(String name) {
    return '$name ने बिल बनाया';
  }

  @override
  String get bonsVoidedNotCounted => 'रद्द। यह बिल बिक्री में नहीं गिना जाता।';

  @override
  String bonsVoidedByNotCounted(String name) {
    return '$name ने रद्द किया। यह बिल बिक्री में नहीं गिना जाता।';
  }

  @override
  String bonsCashBoxId(String id) {
    return 'Kassa ID $id';
  }

  @override
  String get bonsTestReceipt => 'टेस्ट बिल';

  @override
  String get bonsDeviceFailed => 'सिग्नेचर डिवाइस बंद था';

  @override
  String get bonsOutageTitle => 'सिग्नेचर डिवाइस बंद रहा';

  @override
  String bonsOutageStart(String number, String time) {
    return 'शुरू: बिल नं. $number, $time';
  }

  @override
  String bonsOutageEnd(String number, String time) {
    return 'खत्म: बिल नं. $number, $time';
  }

  @override
  String bonsOutageCount(String count) {
    return 'बिना सिग्नेचर वाले बिल: $count';
  }

  @override
  String get bonsProbeSignature => 'टेस्ट सिग्नेचर वाला टेस्ट बिल।';

  @override
  String get bonsQrOnPaper => 'QR कोड प्रिंट किए गए बिल पर भी है।';

  @override
  String get bonsVoidFailed => 'रद्द करना सेव नहीं हो सका। कृपया फिर से करें।';

  @override
  String get bonsVoidOlderThanProbe =>
      'यह बिल टेस्ट सिग्नेचर से पुराना है, इसे रद्द नहीं किया जा सकता।';

  @override
  String get bonsVoidFromTestTime =>
      'यह बिल टेस्ट अवधि का है, इसे रद्द नहीं किया जा सकता।';

  @override
  String bonsVoidQuestion(int number) {
    return 'क्या बिल नं. $number सच में रद्द करें?';
  }

  @override
  String bonsVoidCashBack(String amount) {
    return '$amount कैश वापस देना है।';
  }

  @override
  String get bonsVoidCardHint =>
      'पैसे अपने आप वापस नहीं जाते। कृपया SumUp ऐप में पेमेंट रिफ़ंड करें।';

  @override
  String get bonsVoidConfirmCard => 'रद्द करें, रिफ़ंड SumUp में अलग से';

  @override
  String get bonsVoidConfirm => 'हाँ, रद्द करें';

  @override
  String get itemsTitle => 'आइटम';

  @override
  String get itemsWithChoice => 'विकल्पों के साथ';

  @override
  String itemsPlusDeposit(String amount) {
    return 'साथ में $amount डिपॉज़िट';
  }

  @override
  String get itemsColumnItem => 'आइटम';

  @override
  String get itemsPrice => 'दाम';

  @override
  String get itemsFavorite => 'पसंदीदा';

  @override
  String get itemsInSale => 'बिक्री में';

  @override
  String itemsFavoriteRemove(String name) {
    return '$name को पसंदीदा से हटाएँ';
  }

  @override
  String itemsFavoriteAdd(String name) {
    return '$name को पसंदीदा में जोड़ें';
  }

  @override
  String itemsInSaleLabel(String name) {
    return '$name बिक्री में';
  }

  @override
  String get itemsChangePrice => 'दाम बदलें';

  @override
  String itemsDepositToggle(String amount) {
    return 'डिपॉज़िट $amount';
  }

  @override
  String get itemsVegan => 'वीगन';

  @override
  String get itemsSpicy => 'तीखा';

  @override
  String get itemsTaxRate => 'टैक्स दर';

  @override
  String get itemsChoiceWhenRinging => 'बिल बनाते समय विकल्प';

  @override
  String itemsChoiceGroups(String groups) {
    return '$groups।';
  }

  @override
  String get itemsWriteFailed => 'यह नहीं हो पाया। कृपया फिर से कोशिश करें।';

  @override
  String itemsNewPrice(String amount) {
    return 'नया दाम, अभी $amount';
  }

  @override
  String get itemsApply => 'लागू करें';

  @override
  String get itemsNewItem => 'नया आइटम';

  @override
  String get itemsNewCategory => 'कैटेगरी';

  @override
  String get itemsEditCategory => 'कैटेगरी बदलें';

  @override
  String get itemsName => 'नाम';

  @override
  String get itemsSave => 'सेव करें';

  @override
  String get itemsCreate => 'जोड़ें';

  @override
  String get itemsNext => 'आगे';

  @override
  String get itemsChangeName => 'नाम बदलें';

  @override
  String get itemsCategory => 'कैटेगरी';

  @override
  String get itemsRemove => 'आइटम हटाएँ';

  @override
  String itemsRemoved(String name) {
    return '$name हटाया गया';
  }

  @override
  String itemsRemovedList(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'हटाए गए आइटम ($count)',
      one: 'हटाया गया आइटम ($count)',
    );
    return '$_temp0';
  }

  @override
  String get itemsRestore => 'वापस लाएँ';

  @override
  String get itemsMoveTitle => 'किस कैटेगरी में?';

  @override
  String get categorySheetNewTitle => 'नई कैटेगरी';

  @override
  String get categorySheetEditTitle => 'कैटेगरी बदलें';

  @override
  String get categoryTicketTo => 'पर्ची कहाँ जाए';

  @override
  String get categoryTicketToHint =>
      'यह इस काउंटर पर लागू है। सेटिंग्स में रसोई के अंदर भी बदल सकते हैं।';

  @override
  String get categoryRemove => 'कैटेगरी हटाएँ';

  @override
  String categoryRemoveBlocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'इसमें अभी $count आइटम हैं। कैटेगरी खाली होने पर ही हटा सकते हैं।',
      one: 'इसमें अभी $count आइटम है। कैटेगरी खाली होने पर ही हटा सकते हैं।',
    );
    return '$_temp0';
  }

  @override
  String categoryRemoved(String name) {
    return '$name हटाई गई';
  }

  @override
  String get overviewTitle => 'सारांश';

  @override
  String get overviewRangeToday => 'आज';

  @override
  String get overviewRange7 => '7 दिन';

  @override
  String get overviewRange30 => '30 दिन';

  @override
  String get overviewLast7 => 'पिछले 7 दिन';

  @override
  String get overviewLast30 => 'पिछले 30 दिन';

  @override
  String overviewHourRange(int from, int to) {
    return '$from से $to बजे तक';
  }

  @override
  String overviewSameAsWeekday(String weekday) {
    return 'पिछले $weekday के बराबर';
  }

  @override
  String overviewMoreThanWeekday(int percent, String weekday) {
    return 'पिछले $weekday से $percent % ज़्यादा';
  }

  @override
  String overviewLessThanWeekday(int percent, String weekday) {
    return 'पिछले $weekday से $percent % कम';
  }

  @override
  String overviewSameAsDaysBefore(int days) {
    return 'उससे पहले के $days दिनों के बराबर';
  }

  @override
  String overviewMoreThanDaysBefore(int percent, int days) {
    return 'उससे पहले के $days दिनों से $percent % ज़्यादा';
  }

  @override
  String overviewLessThanDaysBefore(int percent, int days) {
    return 'उससे पहले के $days दिनों से $percent % कम';
  }

  @override
  String get overviewRevenue => 'बिक्री';

  @override
  String get overviewReceipts => 'बिल';

  @override
  String get overviewPerReceipt => 'प्रति बिल';

  @override
  String get overviewVoids => 'रद्द';

  @override
  String get overviewPerHour => 'प्रति घंटा बिक्री';

  @override
  String get overviewPerDay => 'प्रति दिन बिक्री';

  @override
  String get overviewNoneInRange => 'इस अवधि में अभी कोई बिल नहीं है।';

  @override
  String overviewBarLabel(String label, String amount) {
    return '$label, $amount';
  }

  @override
  String get overviewLoadFailed => 'आँकड़े लोड नहीं हो सके।';

  @override
  String get overviewRetry => 'फिर से कोशिश करें';

  @override
  String get overviewPayments => 'पेमेंट के तरीके';

  @override
  String get overviewNoReceipts => 'अभी कोई बिल नहीं।';

  @override
  String get overviewTopItems => 'सबसे ज़्यादा बिके';

  @override
  String get overviewByCategory => 'कैटेगरी के अनुसार';

  @override
  String closeClockTime(String time) {
    return '$time बजे';
  }

  @override
  String closeBonCount(int count, String formatted) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$formatted बिल',
      one: '1 बिल',
    );
    return '$_temp0';
  }

  @override
  String get closeReasonBank => 'बैंक';

  @override
  String get closeReasonPurchase => 'खरीदारी';

  @override
  String get closeReasonChange => 'खुले पैसे';

  @override
  String get closeReasonOther => 'अन्य';

  @override
  String get closeCashIn => 'कैश डालें';

  @override
  String get closeCashOut => 'कैश निकालें';

  @override
  String get closeCloseSheet => 'बंद करें';

  @override
  String get closeAmount => 'रकम';

  @override
  String get closeReason => 'कारण';

  @override
  String get closeSaveCashIn => 'कैश डालना सेव करें';

  @override
  String get closeSaveCashOut => 'कैश निकालना सेव करें';

  @override
  String get closeFloatTitle => 'खुले पैसे';

  @override
  String get closeFloatQuestionDrawer => 'सुबह ड्रॉअर में कितने खुले पैसे थे?';

  @override
  String get closeFloatQuestion => 'सुबह कितने खुले पैसे थे?';

  @override
  String get closeSaveFloat => 'खुले पैसे सेव करें';

  @override
  String get closeNothingTyped => 'अभी कुछ नहीं डाला';

  @override
  String get closeExact => 'बिल्कुल सही';

  @override
  String get closeMissing => 'कम हैं';

  @override
  String get closeTooMuchDrawer => 'ड्रॉअर में ज़्यादा';

  @override
  String get closeTooMuchCash => 'कैश ज़्यादा';

  @override
  String get closeCountDrawer => 'कैश ड्रॉअर गिनें';

  @override
  String get closeCountCash => 'कैश गिनें';

  @override
  String closeStep(int step, int total) {
    return '$total में से चरण $step';
  }

  @override
  String get closeExpectedDrawer => 'हिसाब से ड्रॉअर में';

  @override
  String get closeExpectedCash => 'हिसाब से कैश';

  @override
  String get closeCounted => 'गिने गए';

  @override
  String get closeNext => 'आगे';

  @override
  String get closeLeaveInDrawer => 'ड्रॉअर में छोड़ें';

  @override
  String get closeFloatForTomorrow => 'कल के लिए खुले पैसे';

  @override
  String get closeDifferenceToExpected => 'हिसाब से अंतर';

  @override
  String get closeLeaveQuestionDrawer => 'कितने खुले पैसे ड्रॉअर में रहेंगे?';

  @override
  String get closeLeaveQuestion => 'कितने खुले पैसे रहेंगे?';

  @override
  String get closeMoreThanCounted =>
      'गिने गए पैसों से ज़्यादा ड्रॉअर में नहीं रह सकते।';

  @override
  String get closeYouTakeOut => 'निकालने हैं';

  @override
  String get closeBack => 'वापस';

  @override
  String get closeCloseDay => 'दिन बंद करें';

  @override
  String get closeDayClosed => 'दिन बंद हुआ';

  @override
  String get closeDayIsClosed => 'दिन बंद हो गया है।';

  @override
  String get closeNoOpenDay => 'कोई खुला दिन नहीं है।';

  @override
  String get closeNextDayStarts => 'अगला दिन पहले बिल से शुरू होगा।';

  @override
  String closeTakenOut(String amount) {
    return 'निकाले: $amount';
  }

  @override
  String closeTomorrowDrawer(String amount) {
    return 'कल ड्रॉअर में $amount खुले पैसे होंगे।';
  }

  @override
  String closeTomorrow(String amount) {
    return 'कल $amount खुले पैसे होंगे।';
  }

  @override
  String closeClosedBy(String name, String time) {
    return '$name ने $time बंद किया';
  }

  @override
  String get closePrintReport => 'रिपोर्ट प्रिंट करें';

  @override
  String get closeToKassa => 'बिलिंग पर जाएँ';

  @override
  String get closeReportPrinted => 'रिपोर्ट प्रिंट हुई।';

  @override
  String get closeTitle => 'दिन की क्लोज़िंग';

  @override
  String get closeDay => 'दिन';

  @override
  String get closeMonth => 'महीना';

  @override
  String get closePastDays => 'पिछले दिन';

  @override
  String get closePastDaysNone => 'अभी तक कोई दिन बंद नहीं हुआ है।';

  @override
  String get closePastDaysMore => 'और पुराने दिन दिखाएँ';

  @override
  String get closeClosedPill => 'बंद';

  @override
  String get closeLoadFailed => 'यह नहीं हो पाया। कृपया यह भाग फिर से खोलें।';

  @override
  String get closeDrawer => 'कैश ड्रॉअर';

  @override
  String get closeCash => 'कैश';

  @override
  String get closeFloatMorning => 'सुबह के खुले पैसे';

  @override
  String get closeStillOpen => 'अभी तय नहीं';

  @override
  String get closeCashTakings => 'कैश आमदनी';

  @override
  String closeDeposited(String reason) {
    return 'डाले: $reason';
  }

  @override
  String closeWithdrawn(String reason) {
    return 'निकाले: $reason';
  }

  @override
  String get closeDifference => 'अंतर';

  @override
  String get closeIncome => 'आमदनी';

  @override
  String get closeTotal => 'कुल';

  @override
  String get closeTax => 'टैक्स';

  @override
  String get closeRevenue => 'बिक्री';

  @override
  String get closeOfWhichVat => 'इसमें टैक्स';

  @override
  String closeVatRate(int percent) {
    return 'टैक्स $percent %';
  }

  @override
  String get closeDepositNoVat => 'डिपॉज़िट, बिना टैक्स';

  @override
  String get closeForgotten => 'पिछला दिन अभी बंद नहीं हुआ है।';

  @override
  String get closeNow => 'अभी बंद करें';

  @override
  String get dateMonthShortJanuary => 'जन॰';

  @override
  String get dateMonthShortFebruary => 'फ़र॰';

  @override
  String get dateMonthShortMarch => 'मार्च';

  @override
  String get dateMonthShortApril => 'अप्रैल';

  @override
  String get dateMonthShortMay => 'मई';

  @override
  String get dateMonthShortJune => 'जून';

  @override
  String get dateMonthShortJuly => 'जुल॰';

  @override
  String get dateMonthShortAugust => 'अग॰';

  @override
  String get dateMonthShortSeptember => 'सित॰';

  @override
  String get dateMonthShortOctober => 'अक्टू॰';

  @override
  String get dateMonthShortNovember => 'नव॰';

  @override
  String get dateMonthShortDecember => 'दिस॰';

  @override
  String closeMonthYear(String month, int year) {
    return '$month $year';
  }

  @override
  String closePeriodSameYear(String from, String to, int year) {
    return '$from से $to $year तक';
  }

  @override
  String closePeriodTwoYears(String from, String to) {
    return '$from से $to तक';
  }

  @override
  String closePeriodDates(String from, String to) {
    return '$from से $to तक';
  }

  @override
  String get closeMonthlyReport => 'मासिक हिसाब';

  @override
  String get closeReport => 'हिसाब';

  @override
  String get closePeriod => 'अवधि';

  @override
  String closeFirstMonthlyReport(String date) {
    return 'पहला मासिक हिसाब $date से मिलेगा।';
  }

  @override
  String closeDayMonth(int day, String month) {
    return '$day $month';
  }

  @override
  String get closeNoReceiptsInPeriod => 'इस अवधि में कोई बिल नहीं है।';

  @override
  String get closeRangeHint => 'पहले महीने पर टैप करें, फिर आखिरी पर।';

  @override
  String closeMonthAvailableHint(String month, String date) {
    return '$month का हिसाब $date से मिलेगा, जब महीना खत्म हो जाएगा।';
  }

  @override
  String get closeTestMode => 'टेस्ट मोड';

  @override
  String get closePeriodPrinted => 'हिसाब प्रिंट हुआ।';

  @override
  String get closeSignatureYear => 'सिग्नेचर का वार्षिक बिल';

  @override
  String get closeSignatureMonth => 'सिग्नेचर का मासिक बिल';

  @override
  String get closeSignatureComes => 'अगले बिल के साथ अपने आप बनेगा।';

  @override
  String closeSignatureCreated(String date, String time, int number) {
    return '$date को $time बजे बना, बिल नं. $number';
  }

  @override
  String get closePrint => 'प्रिंट करें';

  @override
  String get closeDays => 'दिन';

  @override
  String get closeMonths => 'महीने';

  @override
  String get closeScreenOnly => 'सिर्फ़ स्क्रीन पर, पर्ची पर नहीं';

  @override
  String get closeAlsoOnPaper => 'पर्ची पर भी';

  @override
  String get closeOneMonth => 'एक महीना';

  @override
  String get closeFromTo => 'से – तक';

  @override
  String get closeYearBefore => 'पिछला साल';

  @override
  String get closeYearAfter => 'अगला साल';

  @override
  String get closeNoPrinter => 'कोई प्रिंटर सेट नहीं है।';

  @override
  String get settingsTitle => 'सेटिंग्स';

  @override
  String settingsRegisterAt(String business) {
    return '$business में Kassa 1';
  }

  @override
  String get settingsDevices => 'इस Kassa के डिवाइस';

  @override
  String get settingsDrawer => 'कैश ड्रॉअर';

  @override
  String get settingsDrawerHelp => 'कैश ड्रॉअर न हो तो बंद करें।';

  @override
  String get settingsDeviceTest => 'डिवाइस टेस्ट करें';

  @override
  String get settingsDeviceTestHelp => 'टेस्ट प्रिंट, ड्रॉअर खोलें।';

  @override
  String get settingsDisplay => 'डिस्प्ले';

  @override
  String get settingsImages => 'फ़ोटो वाले आइटम';

  @override
  String get settingsImagesHelp => 'फ़ोटो के साथ बड़े बटन।';

  @override
  String get settingsView => 'थीम';

  @override
  String get settingsViewHelp =>
      'शाम को और अंधेरी जगह में डार्क थीम आँखों के लिए आरामदायक है।';

  @override
  String get settingsThemeSystem => 'टैबलेट जैसा';

  @override
  String get settingsThemeLight => 'लाइट';

  @override
  String get settingsThemeDark => 'डार्क';

  @override
  String get settingsRegister => 'बिलिंग';

  @override
  String get settingsVoidChef => 'सिर्फ़ मैनेजर रद्द करे';

  @override
  String get settingsVoidChefHelp => 'तब स्टाफ बिल रद्द नहीं कर सकता।';

  @override
  String get settingsPayments => 'पेमेंट';

  @override
  String get settingsSplitPayment => 'कुछ कैश, बाकी कार्ड';

  @override
  String get settingsCardTip => 'कार्ड पेमेंट पर टिप';

  @override
  String get settingsDiscount => 'छूट';

  @override
  String get settingsOpenAmount => 'कोई भी रकम';

  @override
  String get settingsAccessOff => 'बंद';

  @override
  String get settingsAccessAll => 'सभी';

  @override
  String get settingsAccessChef => 'सिर्फ़ मैनेजर';

  @override
  String get settingsKind => 'Kassa का प्रकार';

  @override
  String get settingsKindImbiss => 'स्नैक बार';

  @override
  String get settingsKindImbissHelp => 'बिल बनाएँ और तुरंत पैसे लें';

  @override
  String get settingsKindRestaurant => 'रेस्टोरेंट';

  @override
  String get settingsKindRestaurantHelp => 'टेबल और खुले ऑर्डर';

  @override
  String settingsKindBlocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ऑर्डर खुले हैं। पहले पेमेंट लें या रद्द करें।',
      one: '1 ऑर्डर खुला है। पहले पेमेंट लें या रद्द करें।',
    );
    return '$_temp0';
  }

  @override
  String get settingsKindPlanLocked =>
      'रेस्टोरेंट एक अलग प्लान है। अपने प्रोवाइडर से पूछें।';

  @override
  String settingsKindPlanPending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'आपका प्लान स्नैक बार है। $count खुले ऑर्डर का पेमेंट होते ही या उनके रद्द होते ही Kassa स्नैक बार पर बदल जाएगी।',
      one: 'आपका प्लान स्नैक बार है। खुले ऑर्डर का पेमेंट होते ही या उसके रद्द होते ही Kassa स्नैक बार पर बदल जाएगी।',
    );
    return '$_temp0';
  }

  @override
  String get settingsKindPlanRestaurant =>
      'आपका प्लान रेस्टोरेंट है। किसी एक Kassa को स्नैक बार पर सेट किया जा सकता है, जैसे पिकअप काउंटर पर।';

  @override
  String get settingsTables => 'टेबल';

  @override
  String get settingsTableCount => 'टेबलों की संख्या';

  @override
  String get settingsOrderCancel => 'ऑर्डर रद्द करना';

  @override
  String get settingsDepositReturn => 'डिपॉज़िट वापसी';

  @override
  String get settingsVoucher => 'वाउचर';

  @override
  String get settingsVoucherInfo => 'वाउचर बेचें और इस्तेमाल करें';

  @override
  String get settingsInvoice => 'कंपनी को इनवॉइस';

  @override
  String get settingsInvoiceInfo =>
      'ग्राहक के नाम और पते के साथ बिल प्रिंट करें';

  @override
  String get settingsReceiptTitle => 'ग्राहक का बिल';

  @override
  String get settingsReceiptAlways => 'हमेशा प्रिंट करें';

  @override
  String get settingsReceiptAlwaysInfo => 'हर बिक्री के बाद, पहले की तरह';

  @override
  String get settingsReceiptBoth => 'प्रिंट और डिजिटल';

  @override
  String get settingsReceiptBothInfo => 'प्रिंट करें और साथ में QR कोड दिखाएँ';

  @override
  String get settingsReceiptDigital => 'डिजिटल, ज़रूरत पर प्रिंट';

  @override
  String get settingsReceiptDigitalInfo =>
      'QR कोड दिखाएँ, टैप करने पर ही प्रिंट';

  @override
  String get settingsReceiptNeedsServer =>
      'यह तभी चलेगा जब Kassa सर्वर से जुड़ी हो।';

  @override
  String get settingsReceiptQrHint =>
      'ग्राहक को स्क्रीन पर QR कोड दिखना चाहिए।';

  @override
  String settingsVersion(String version) {
    return 'Kassa वर्शन $version';
  }

  @override
  String get kitchenTitle => 'रसोई';

  @override
  String get kitchenVoided => 'रद्द';

  @override
  String get kitchenCopy => 'कॉपी';

  @override
  String get kitchenSample => 'टेस्ट';

  @override
  String kitchenTable(int number) {
    return 'टेबल $number';
  }

  @override
  String kitchenCounter(int number) {
    return 'काउंटर $number';
  }

  @override
  String kitchenMovedTo(String from, String to) {
    return '$from अब $to है';
  }

  @override
  String get settingsKitchen => 'रसोई';

  @override
  String get settingsKitchenMode => 'रसोई पर्ची';

  @override
  String get settingsKitchenOff => 'बंद';

  @override
  String get settingsKitchenAtReceiptPrinter => 'बिल प्रिंटर पर';

  @override
  String get settingsKitchenAtKitchenPrinter => 'रसोई प्रिंटर पर';

  @override
  String get settingsKitchenLanguage => 'रसोई पर्ची की भाषा';

  @override
  String get settingsKitchenNoPrinter =>
      'कोई रसोई प्रिंटर सेट नहीं है। रसोई पर्ची नहीं छपेगी।';

  @override
  String get settingsKitchenCategories => 'रसोई के लिए कैटेगरी';

  @override
  String get settingsKitchenCategoryOn => 'रसोई पर्ची पर आती हैं';

  @override
  String get settingsKitchenCategoryOff => 'रसोई पर्ची पर नहीं आतीं';

  @override
  String get settingsKitchenPreview => 'प्रीव्यू';

  @override
  String get settingsKitchenSample => 'टेस्ट प्रिंट करें';

  @override
  String get settingsKitchenSamplePrinting => 'प्रिंट हो रहा है …';

  @override
  String get settingsKitchenSamplePrinted => 'टेस्ट प्रिंट हुआ।';

  @override
  String get kassaKitchenNotPrinted => 'रसोई पर्ची प्रिंट नहीं हुई';

  @override
  String get kassaKitchenPrint => 'रसोई पर्ची प्रिंट करें';

  @override
  String get kassaKitchenPrinting => 'रसोई पर्ची प्रिंट हो रही है …';

  @override
  String get kassaKitchenPrinted => 'रसोई पर्ची प्रिंट हुई।';

  @override
  String get bonsKitchenNothing => 'इस बिल में रसोई के लिए कुछ नहीं है।';

  @override
  String get settingsKitchenNoReceiptPrinter =>
      'कोई बिल प्रिंटर सेट नहीं है। रसोई पर्ची नहीं छपेगी।';

  @override
  String kassaKitchenLateMore(int count) {
    return 'और रसोई पर्चियाँ प्रिंट नहीं हुईं: $count';
  }

  @override
  String get kassaKitchenDismiss => 'छिपाएँ';

  @override
  String get tipGuestPays => 'ग्राहक देगा';

  @override
  String get tipTip => 'टिप';

  @override
  String get tipNone => 'बिना टिप';

  @override
  String tipToTerminal(String amount) {
    return 'टर्मिनल पर $amount';
  }

  @override
  String tipConfirm(String amount) {
    return 'टिप $amount?';
  }

  @override
  String get tipConfirmYes => 'हाँ, सही है';

  @override
  String get tipConfirmNo => 'बदलें';

  @override
  String get tipTooLow => 'रकम कुल से कम है।';

  @override
  String kassaTipDone(String amount) {
    return 'इसमें टिप $amount';
  }

  @override
  String unclearTip(String amount) {
    return 'इसमें टिप $amount';
  }

  @override
  String get closeReasonTip => 'टिप';

  @override
  String get splitWhole => 'पूरी रकम';

  @override
  String get splitPart => 'कुछ कैश';

  @override
  String get splitCashPart => 'कैश हिस्सा';

  @override
  String get splitRest => 'बाकी कार्ड से';

  @override
  String splitGo(String amount) {
    return 'कार्ड पर आगे $amount';
  }

  @override
  String get splitNeedCash => 'कैश हिस्सा डालें।';

  @override
  String splitRestTooSmall(String amount) {
    return 'कार्ड से बाकी कम से कम $amount हो।';
  }

  @override
  String splitCardFailed(String amount) {
    return 'कार्ड से पेमेंट नहीं हुआ। $amount कैश वापस दें या फिर से कोशिश करें।';
  }

  @override
  String kassaCashPartDone(String amount) {
    return 'कैश हिस्सा $amount';
  }

  @override
  String unclearCashPart(String amount) {
    return 'कैश हिस्सा $amount पहले ही ले लिया गया है।';
  }

  @override
  String unclearReturnCash(String amount) {
    return '$amount कैश वापस दें।';
  }

  @override
  String bonsVoidMixedCash(String amount) {
    return '$amount कैश वापस दें।';
  }

  @override
  String bonsVoidCardBack(String amount) {
    return 'SumUp में $amount रिफ़ंड करें।';
  }

  @override
  String bonsVoidCardBackTip(String amount, String tip) {
    return 'SumUp में $amount रिफ़ंड करें, इसमें $tip टिप है।';
  }

  @override
  String bonsVoidCashIn(String amount) {
    return 'आपको $amount कैश वापस मिलेगा।';
  }

  @override
  String bonsVoidVoucherBack(String code, String amount) {
    return 'वाउचर $code में $amount वापस जाएँगे।';
  }

  @override
  String bonsVoidVoucherSold(String code) {
    return 'इसके बाद वाउचर $code मान्य नहीं रहेगा। कृपया वाउचर पर्ची वापस लें।';
  }

  @override
  String get discountTitle => 'छूट';

  @override
  String discountOn(String what) {
    return 'छूट इस पर: $what';
  }

  @override
  String get discountWholeReceipt => 'पूरा बिल';

  @override
  String get discountReason => 'कारण';

  @override
  String get discountReasonRegular => 'नियमित ग्राहक';

  @override
  String get discountReasonStaff => 'स्टाफ';

  @override
  String get discountReasonComplaint => 'शिकायत';

  @override
  String get discountReasonPromotion => 'ऑफ़र';

  @override
  String get discountReasonInvitation => 'मुफ़्त';

  @override
  String get discountHeight => 'कितनी';

  @override
  String get discountAmount => 'रकम';

  @override
  String get discountNew => 'नया';

  @override
  String get discountRemove => 'हटाएँ';

  @override
  String get discountApply => 'लागू करें';

  @override
  String get discountLineHint =>
      'सिर्फ़ एक लाइन के लिए बिल में उस लाइन पर टैप करें।';

  @override
  String discountRowPercent(int percent, String reason) {
    return '−$percent % $reason';
  }

  @override
  String discountRowAmount(String reason) {
    return 'छूट $reason';
  }

  @override
  String get openAmountTitle => 'कोई भी रकम';

  @override
  String get openAmountAmount => 'रकम';

  @override
  String get openAmountTax => 'टैक्स दर';

  @override
  String get openAmountAdd => 'बिल में जोड़ें';

  @override
  String get openAmountNeedTax => 'टैक्स दर चुनें';

  @override
  String openAmountLine(int percent) {
    return 'अन्य $percent %';
  }

  @override
  String get closeDiscounts => 'छूट';

  @override
  String get closeCardTip => 'कार्ड टिप';

  @override
  String get closeCardAccount => 'कार्ड खाते में';

  @override
  String get bonsSubtotal => 'सबटोटल';

  @override
  String get bonsTipIncluded => 'इसमें टिप';

  @override
  String get kassaMore => 'और';

  @override
  String get kassaDepositReturn => 'डिपॉज़िट वापसी';

  @override
  String get depositReturnTotal => 'वापसी';

  @override
  String get depositReturnAdd => 'बिल में जोड़ें';

  @override
  String kassaPayOut(String amount) {
    return '$amount कैश लौटाएँ';
  }

  @override
  String get kassaDepositReturnDenied =>
      'डिपॉज़िट वापसी आपके लिए चालू नहीं है।';

  @override
  String get kassaPayOutDone => 'लौटाएँ';

  @override
  String get kassaVoucher => 'वाउचर';

  @override
  String get voucherSell => 'बेचें';

  @override
  String get voucherCheck => 'जाँचें';

  @override
  String get voucherOther => 'दूसरी रकम';

  @override
  String get voucherAdd => 'बिल में जोड़ें';

  @override
  String voucherRange(String min, String max) {
    return '$min से $max तक';
  }

  @override
  String get voucherNotWithRedeem => 'इस बिल का पेमेंट वाउचर से हो रहा है।';

  @override
  String get voucherCode => 'कोड';

  @override
  String get voucherValue => 'मूल्य';

  @override
  String get voucherBalance => 'बैलेंस';

  @override
  String get voucherUnknown => 'यह वाउचर Kassa में नहीं है।';

  @override
  String get voucherReadFailed => 'यह नहीं हो पाया। कृपया फिर से करें।';

  @override
  String get voucherStateActive => 'मान्य';

  @override
  String get voucherStateEmpty => 'खत्म';

  @override
  String get voucherStateVoided => 'रद्द';

  @override
  String get voucherStateOverdrawn => 'माइनस में';

  @override
  String get voucherIsTest => 'टेस्ट वाउचर';

  @override
  String get voucherMoveSale => 'बेचा गया';

  @override
  String get voucherMoveRedeem => 'इस्तेमाल हुआ';

  @override
  String get voucherMoveVoidSale => 'बिक्री रद्द';

  @override
  String get voucherMoveVoidRedeem => 'इस्तेमाल रद्द';

  @override
  String get voucherMoveOther => 'अन्य एंट्री';

  @override
  String get voucherPrint => 'वाउचर प्रिंट करें';

  @override
  String get bonsVoidVoucherRedeemed =>
      'वाउचर पहले ही इस्तेमाल हो चुका है। यह बिल रद्द नहीं हो सकता।';

  @override
  String get bonsVoucherPrinted => 'वाउचर प्रिंट हुआ';

  @override
  String get kassaPayVoucher => 'वाउचर';

  @override
  String get voucherRedeemTitle => 'वाउचर इस्तेमाल करें';

  @override
  String get voucherDue => 'देय राशि';

  @override
  String get voucherUse => 'अभी इस्तेमाल';

  @override
  String get voucherLeft => 'वाउचर में बाकी';

  @override
  String voucherRedeemAll(String amount) {
    return '$amount इस्तेमाल करें';
  }

  @override
  String voucherRedeemPart(String amount, String rest) {
    return '$amount इस्तेमाल करें, बाकी $rest';
  }

  @override
  String get voucherEmpty => 'यह वाउचर खत्म हो चुका है।';

  @override
  String get voucherVoided => 'यह वाउचर रद्द है।';

  @override
  String get voucherTestOnly => 'यह टेस्ट वाउचर है।';

  @override
  String get voucherLiveOnly => 'यह वाउचर टेस्ट मोड में नहीं चलता।';

  @override
  String get voucherAlreadyOnReceipt => 'यह वाउचर पहले से बिल पर है।';

  @override
  String get kassaDue => 'बाकी देय';

  @override
  String get kassaFinishVoucher => 'वाउचर से पूरा करें';

  @override
  String get kassaPaidByVoucher => 'वाउचर से पेमेंट हुआ';

  @override
  String get voucherChanged => 'बैलेंस बदल गया है। कृपया फिर से देखें।';

  @override
  String unclearVoucherPart(String amount) {
    return 'वाउचर से $amount';
  }

  @override
  String voucherWithCode(String code) {
    return 'वाउचर $code';
  }

  @override
  String get invoiceButton => 'कंपनी को इनवॉइस';

  @override
  String get invoiceRecipient => 'इनवॉइस किसके नाम';

  @override
  String get invoicePrint => 'इनवॉइस प्रिंट करें';

  @override
  String get invoiceChange => 'बदलें';

  @override
  String get invoicePrinted => 'इनवॉइस प्रिंट हुआ।';

  @override
  String get invoiceHint400 =>
      '400 € से ऊपर: इनवॉइस में ग्राहक का नाम और पता चाहिए।';

  @override
  String get customerPickerTitle => 'कंपनी ग्राहक चुनें';

  @override
  String get customerAll => 'सभी';

  @override
  String get customerNew => 'नया ग्राहक';

  @override
  String get customerEmpty => 'अभी कोई कंपनी ग्राहक सेव नहीं है।';

  @override
  String get customerFormTitle => 'इनवॉइस किसके नाम';

  @override
  String get customerName => 'कंपनी का नाम';

  @override
  String get customerAddress1 => 'गली और मकान नंबर';

  @override
  String get customerAddress2 => 'पिन कोड और शहर';

  @override
  String get customerVatId => 'VAT नंबर (अगर है)';

  @override
  String get customerKeep => 'कंपनी ग्राहक के रूप में सेव करें';

  @override
  String get customerSave => 'लागू करें';

  @override
  String get customerCancel => 'कैंसल';

  @override
  String get customerSaveFailed => 'यह नहीं हो पाया। कृपया फिर से करें।';

  @override
  String get customerNameMissing => 'कृपया नाम डालें।';

  @override
  String get customerAddressMissing => 'कृपया पता डालें।';

  @override
  String get customerVatIdMissing =>
      '10.000 € से ऊपर इनवॉइस में ग्राहक का VAT नंबर चाहिए।';

  @override
  String get customerTooLong => 'टेक्स्ट बहुत लंबा है।';

  @override
  String get kassaReceiptQrCaption => 'बिल अपने फ़ोन में ले जाएँ';

  @override
  String get kassaPrintReceiptNow => 'बिल प्रिंट करें';

  @override
  String get kassaReceiptOfflinePrinted =>
      'इंटरनेट नहीं है, बिल प्रिंट हो रहा है।';

  @override
  String get kassaReceiptOfflineLater =>
      'इंटरनेट नहीं है: डिजिटल बिल बाद में मिलेगा।';

  @override
  String get bonsDeliveryTitle => 'बिल';

  @override
  String get bonsDeliveryPrinted => 'प्रिंट हुआ';

  @override
  String get bonsDeliveryDigital => 'डिजिटल दिखाया';

  @override
  String get closeVoucherPaid => 'वाउचर से पेमेंट';

  @override
  String get closeVoucherSold => 'बेचे गए वाउचर';

  @override
  String get closeDepositReturn => 'डिपॉज़िट वापसी';

  @override
  String get closeTaxVouchers => 'इसमें वाउचर';

  @override
  String get bonsPaymentVoucher => 'वाउचर';

  @override
  String get bonsFilterVoucher => 'वाउचर';

  @override
  String get bonsCashPaidOut => 'कैश लौटाया';

  @override
  String get bonsVoucherLeft => 'बाकी बैलेंस';

  @override
  String get tablesInstantSale => 'तुरंत बिक्री';

  @override
  String get tablesNewCounterOrder => 'नया काउंटर ऑर्डर';

  @override
  String tablesTable(int number) {
    return 'टेबल $number';
  }

  @override
  String tablesCounter(int number) {
    return 'काउंटर $number';
  }

  @override
  String tablesSince(String time) {
    return '$time से';
  }

  @override
  String get tablesNotOrdered => 'नहीं भेजा';

  @override
  String get tablesKitchenMissing => 'रसोई पर्ची नहीं छपी';

  @override
  String tablesHandheldReceiptMissing(int number, String name) {
    return 'हैंडहेल्ड से $name का बिल $number प्रिंट नहीं हुआ।';
  }

  @override
  String tablesHandheldReceiptMissingPlain(int number) {
    return 'हैंडहेल्ड से बिल $number प्रिंट नहीं हुआ।';
  }

  @override
  String get tablesInterim => 'अस्थायी बिल';

  @override
  String get tablesCardPending => 'कार्ड पेमेंट बाकी';

  @override
  String get tablesBackToTables => 'टेबल';

  @override
  String get closeOrders => 'ऑर्डर';

  @override
  String get closeOpenOrders => 'खुले ऑर्डर';

  @override
  String closeOpenOrdersHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ऑर्डर खुले रहेंगे और कल फिर दिखेंगे।',
      one: '1 ऑर्डर खुला रहेगा और कल फिर दिखेगा।',
    );
    return '$_temp0';
  }

  @override
  String get closeCancelledBefore => 'बिल से पहले रद्द';

  @override
  String get orderOrdered => 'ऑर्डर हो चुका';

  @override
  String get orderNew => 'नया';

  @override
  String orderRound(int round, String time) {
    return 'राउंड $round, $time';
  }

  @override
  String get orderPlace => 'ऑर्डर भेजें';

  @override
  String get orderPay => 'पेमेंट';

  @override
  String orderLinePaid(int count) {
    return '$count का पेमेंट हुआ';
  }

  @override
  String get orderNewEmpty => 'अभी कुछ नया नहीं';

  @override
  String get orderClearNew => 'खाली करें';

  @override
  String get orderNewCleared => 'नई लाइनें हटाई गईं';

  @override
  String orderKitchenMissing(String name) {
    return '$name की एक रसोई पर्ची प्रिंट नहीं हुई। कृपया रसोई में देखें।';
  }

  @override
  String get orderKitchenPrint => 'प्रिंट करें';

  @override
  String get orderRoundReprint => 'रसोई पर्ची फिर से';

  @override
  String get orderReasonWrongEntry => 'गलती से डाला';

  @override
  String get orderReasonGuestDeclined => 'ग्राहक को नहीं चाहिए';

  @override
  String get orderReasonSoldOut => 'खत्म हो गया';

  @override
  String get orderReasonComplaint => 'शिकायत';

  @override
  String get orderReasonNotPaid => 'पेमेंट नहीं हुआ';

  @override
  String get orderCancelTitle => 'रद्द करें';

  @override
  String orderCancelOpenCount(int count) {
    return '$count बाकी';
  }

  @override
  String get orderCancelQuantity => 'मात्रा';

  @override
  String get orderCancelReason => 'कारण';

  @override
  String get orderCancelConfirm => 'रद्द करें';

  @override
  String get orderCancelAllOpen => 'सभी बाकी रद्द करें';

  @override
  String orderCancelAllQuestion(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'सभी $count बाकी आइटम रद्द करें?',
      one: 'बाकी आइटम रद्द करें?',
    );
    return '$_temp0 इसे वापस नहीं लिया जा सकता।';
  }

  @override
  String orderCancelAllNew(int count, String lines) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'साथ में “नया” की $count लाइनें भी हट जाएँगी: $lines।',
      one: 'साथ में “नया” की $count लाइन भी हट जाएगी: $lines।',
    );
    return '$_temp0';
  }

  @override
  String get orderCancelAllConfirm => 'सब रद्द करें';

  @override
  String get orderCancelBack => 'वापस';

  @override
  String get orderCancelChefOnly =>
      'ऑर्डर किया हुआ सिर्फ़ मैनेजर रद्द कर सकता है।';

  @override
  String get orderPayAll => 'सब';

  @override
  String get orderPayAllHint => 'सब बाकी एक बिल पर';

  @override
  String get orderPaySplit => 'अलग-अलग';

  @override
  String get orderPaySplitHint => 'आइटम दर आइटम कई बिलों पर';

  @override
  String get orderSplitTitle => 'अलग-अलग पेमेंट';

  @override
  String get orderSplitTable => 'टेबल पर';

  @override
  String get orderSplitBill => 'यह बिल';

  @override
  String get orderSplitTakeAll => 'सब';

  @override
  String get orderSplitContinue => 'आगे';

  @override
  String get orderSplitBack => 'वापस';

  @override
  String get orderSplitTableEmpty => 'सब कुछ इस बिल पर है।';

  @override
  String get orderSplitBillEmpty =>
      'टेबल वाले आइटम पर टैप करें, वह यहाँ आ जाएगा।';

  @override
  String orderSplitRow(
    int quantity,
    String details,
    String amount,
    String column,
    String target,
  ) {
    return '$quantity बार $details, $amount यूरो, $column, टैप करने पर $target में जाएगा';
  }

  @override
  String get orderPayBack => 'वापस';

  @override
  String get orderPayNextBill => 'अगला बिल';

  @override
  String get orderPayDone => 'हो गया';

  @override
  String get orderPayChanged => 'यह ऑर्डर बदल गया है। कृपया फिर से चुनें।';

  @override
  String unclearOrderUnreadable(String name) {
    return 'यह बिल दोबारा नहीं बन सकता। “नहीं” चुनें: $name खुला रहेगा और उसका फिर से पेमेंट लिया जा सकता है। अगर पैसे SumUp में आ गए हैं, तो पहले SumUp ऐप में रिफ़ंड करें।';
  }

  @override
  String unclearOrderEffectPaidPrint(String name) {
    return 'Kassa बिल को कार्ड पेमेंट के रूप में दर्ज करके प्रिंट करेगी। तब $name के आइटम का पेमेंट हो जाएगा।';
  }

  @override
  String unclearOrderEffectPaid(String name) {
    return 'Kassa बिल को कार्ड पेमेंट के रूप में दर्ज करेगी। तब $name के आइटम का पेमेंट हो जाएगा।';
  }

  @override
  String unclearOrderEffectOpen(String name) {
    return 'Kassa पेमेंट हटा देगी। $name खुला रहेगा और उसका फिर से पेमेंट लिया जा सकता है; बिलिंग में अभी का बिल वैसा ही रहेगा।';
  }

  @override
  String get orderInterim => 'अस्थायी बिल';

  @override
  String get orderMoveTable => 'टेबल बदलें';

  @override
  String get orderOrderFirst => 'पहले ऑर्डर भेजें।';

  @override
  String get orderNothingOpen => 'कुछ बाकी नहीं।';

  @override
  String get orderInterimPrinting => 'अस्थायी बिल प्रिंट हो रहा है …';

  @override
  String get orderInterimPrinted => 'अस्थायी बिल प्रिंट हुआ।';

  @override
  String get orderInterimNotRecorded =>
      'अस्थायी बिल प्रिंट हुआ, लेकिन रिकॉर्ड में दर्ज नहीं हुआ।';

  @override
  String get orderInterimFailed =>
      'अस्थायी बिल नहीं बन पाया। कृपया फिर से करें।';

  @override
  String get orderMoveNoFreeTable => 'कोई टेबल खाली नहीं है।';

  @override
  String get bonsTabReceipts => 'बिल';

  @override
  String get bonsTabOrders => 'ऑर्डर';

  @override
  String get bonsOrderOpen => 'खुला';

  @override
  String get bonsOrderPaid => 'पेमेंट हुआ';

  @override
  String get bonsOrderCancelled => 'रद्द';

  @override
  String get bonsOrdersNone => 'आज अभी तक कोई ऑर्डर नहीं है।';

  @override
  String get bonsOrderNothingSelected =>
      'रिकॉर्ड देखने के लिए किसी ऑर्डर पर टैप करें।';

  @override
  String get bonsLogOpened => 'खोला गया';

  @override
  String bonsLogRound(int round, String lines) {
    return 'राउंड $round: $lines';
  }

  @override
  String bonsLogCancelled(String lines, String reason) {
    return 'रद्द: $lines, $reason';
  }

  @override
  String bonsLogInterim(String amount) {
    return 'अस्थायी बिल $amount';
  }

  @override
  String bonsLogMoved(String from, String to) {
    return '$from अब $to है';
  }

  @override
  String bonsLogPaid(int number, String amount) {
    return 'बिल $number से पेमेंट: $amount';
  }

  @override
  String bonsLogPaymentVoided(int number) {
    return 'बिल $number रद्द';
  }

  @override
  String get bonsLogReopened => 'फिर से खोला गया';

  @override
  String get bonsLogClosed => 'पूरा हुआ';

  @override
  String get bonsLogOther => 'अन्य एंट्री';

  @override
  String get bonsLogBack => 'रिकॉर्ड पर वापस';

  @override
  String bonsVoidReopensAt(String name) {
    return 'इसके बाद ये लाइनें $name पर फिर से खुली रहेंगी।';
  }

  @override
  String get bonsVoidReopensCounter =>
      'इसके बाद ये लाइनें काउंटर ऑर्डर के रूप में फिर से खुली रहेंगी।';

  @override
  String get kitchenStationBar => 'बार';

  @override
  String get kitchenStationSchank => 'ड्रिंक्स';

  @override
  String get kitchenStationGrill => 'ग्रिल';

  @override
  String get kitchenStationPizza => 'पिज़्ज़ा';

  @override
  String get kitchenStationSushi => 'सुशी';

  @override
  String get kitchenStationCold => 'कोल्ड किचन';

  @override
  String get kitchenStationDessert => 'डेज़र्ट';

  @override
  String get kitchenStationKitchen2 => 'रसोई 2';

  @override
  String kitchenCourseHold(int number) {
    return 'कोर्स $number: रुकें';
  }

  @override
  String get kitchenCall => 'अब बनाएँ';

  @override
  String kitchenCourse(int number) {
    return 'कोर्स $number';
  }

  @override
  String get stationKitchen => 'रसोई';

  @override
  String get stationBar => 'बार';

  @override
  String get stationSchank => 'ड्रिंक्स';

  @override
  String get stationGrill => 'ग्रिल';

  @override
  String get stationPizza => 'पिज़्ज़ा';

  @override
  String get stationSushi => 'सुशी';

  @override
  String get stationCold => 'कोल्ड किचन';

  @override
  String get stationDessert => 'डेज़र्ट';

  @override
  String get stationKitchen2 => 'रसोई 2';

  @override
  String stationSlipMissing(String station) {
    return 'रसोई पर्ची नहीं छपी: $station';
  }

  @override
  String stationNotPrinted(String stations) {
    return 'रसोई पर्ची प्रिंट नहीं हुई: $stations';
  }

  @override
  String stationSlipMissingHint(String name, String station) {
    return '$name की एक रसोई पर्ची प्रिंट नहीं हुई। कृपया स्टेशन $station पर देखें।';
  }

  @override
  String get stationAdd => 'एक और स्टेशन';

  @override
  String get stationSheetTitle => 'स्टेशन';

  @override
  String get stationPrints => 'प्रिंट होगा';

  @override
  String get stationOwnPrinter => 'अपना प्रिंटर';

  @override
  String get stationNoPrinter =>
      'कोई प्रिंटर सेट नहीं है। इस स्टेशन से रसोई पर्ची नहीं छपेगी।';

  @override
  String get stationRemove => 'स्टेशन हटाएँ';

  @override
  String stationRemoveQuestion(String name) {
    return 'स्टेशन $name हटाएँ? इसकी कैटेगरी फिर से रसोई में चली जाएँगी। इस स्टेशन की जो रसोई पर्चियाँ अभी नहीं छपीं, वे छिप जाएँगी।';
  }

  @override
  String get stationRemoveConfirm => 'हटाएँ';

  @override
  String get stationRemoveBack => 'वापस';

  @override
  String stationRemoveBlocked(int count) {
    return 'यह तभी होगा जब कोई ऑर्डर खुला न हो। खुले: $count।';
  }

  @override
  String get stationNone => 'कोई पर्ची नहीं';

  @override
  String get stationCategories => 'हर कैटेगरी का स्टेशन';

  @override
  String get courseSetting => 'कोर्स';

  @override
  String get courseSettingHelp =>
      'स्टार्टर और मेन कोर्स साथ में ऑर्डर करें। रसोई आपके कहने तक रुकेगी।';

  @override
  String courseBlocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ऑर्डर में एक कोर्स अभी रुका है। पहले उसे शुरू कराएँ।',
      one: '1 ऑर्डर में एक कोर्स अभी रुका है। पहले उसे शुरू कराएँ।',
    );
    return '$_temp0';
  }

  @override
  String get courseNext => 'अगला कोर्स';

  @override
  String courseNumber(int n) {
    return 'कोर्स $n';
  }

  @override
  String courseWaitingMark(int n) {
    return 'रुका · कोर्स $n';
  }

  @override
  String get courseRemove => 'कोर्स की लाइन हटाएँ';

  @override
  String courseCall(int n) {
    return 'कोर्स $n शुरू कराएँ';
  }

  @override
  String courseWaiting(int n) {
    return 'कोर्स $n रुका है';
  }

  @override
  String courseCalledLog(int n) {
    return 'कोर्स $n शुरू कराया';
  }

  @override
  String get courseCallFailed => 'शुरू कराना सेव नहीं हुआ। कृपया फिर से करें।';

  @override
  String get soldOutToday => 'आज खत्म';

  @override
  String get soldOutBack => 'फिर से उपलब्ध';

  @override
  String get soldOutLabel => 'खत्म';

  @override
  String get soldOutLockToday => 'आज के लिए बंद करें';

  @override
  String soldOutCloseHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count आइटम आज खत्म हैं और कल फिर मिलेंगे।',
      one: '$count आइटम आज खत्म है और कल फिर मिलेगा।',
    );
    return '$_temp0';
  }

  @override
  String get soldOutLockFailed => 'रद्द हुआ। आइटम बंद नहीं हुआ।';

  @override
  String openOrdersNotice(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ऑर्डर खुले हैं',
      one: '$count ऑर्डर खुला है',
    );
    return '$_temp0';
  }

  @override
  String get openOrdersOpen => 'खोलें';

  @override
  String get openOrdersBack => 'बिलिंग पर वापस';

  @override
  String orderDoneToast(String name) {
    return '$name का ऑर्डर पूरा हुआ।';
  }

  @override
  String get roomSectionTitle => 'कमरे';

  @override
  String get roomEmptyHint => 'कई कमरे हैं? पहला कमरा जोड़ें।';

  @override
  String get roomAdd => 'कमरा जोड़ें';

  @override
  String get roomSheetTitle => 'कमरा';

  @override
  String get roomFirstTable => 'पहली टेबल';

  @override
  String get roomCount => 'संख्या';

  @override
  String roomRange(int first, int last) {
    return 'टेबल $first से $last';
  }

  @override
  String roomRangeOne(int number) {
    return 'टेबल $number';
  }

  @override
  String get roomRemove => 'कमरा हटाएँ';

  @override
  String roomRemoveQuestion(String name) {
    return 'कमरा $name हटाएँ?';
  }

  @override
  String get roomRemoveConfirm => 'हटाएँ';

  @override
  String get roomRemoveBack => 'वापस';

  @override
  String roomRemoveBlocked(int count) {
    return 'यह तभी होगा जब इस कमरे में कोई ऑर्डर खुला न हो। खुले: $count।';
  }

  @override
  String get roomTablesHint => 'टेबल कमरों में सेट हैं।';

  @override
  String get roomNameLokal => 'डाइनिंग हॉल';

  @override
  String get roomNameGastgarten => 'गार्डन';

  @override
  String get roomNameTerrasse => 'टैरेस';

  @override
  String get roomNameBar => 'बार';

  @override
  String get roomNameSaal => 'बड़ा हॉल';

  @override
  String get roomNameStueberl => 'छोटा कमरा';

  @override
  String get roomNameWintergarten => 'ग्लास रूम';

  @override
  String get roomNameOben => 'ऊपर';

  @override
  String get roomNameKeller => 'बेसमेंट';

  @override
  String get roomNameNebenraum => 'बगल का कमरा';

  @override
  String roomTabBusy(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count टेबल भरी हैं',
      one: '1 टेबल भरी है',
    );
    return '$name, $_temp0';
  }

  @override
  String get planArrange => 'लेआउट';

  @override
  String get planArrangeDone => 'हो गया';

  @override
  String get planArrangeHint => 'टेबल पर टैप करें, फिर उसकी जगह पर टैप करें।';

  @override
  String get planNoSpace => 'यहाँ जगह नहीं है।';

  @override
  String get planShapeSquare => 'चौकोर';

  @override
  String get planShapeRound => 'गोल';

  @override
  String get planShapeWide => 'चौड़ी';

  @override
  String get planShapeTall => 'लंबी';

  @override
  String get planTakeOut => 'प्लान से हटाएँ';

  @override
  String get planSelected => 'चुनी गई';

  @override
  String planCell(int column, int row) {
    return 'कॉलम $column, लाइन $row';
  }

  @override
  String get allergenRowLabel => 'एलर्जन';

  @override
  String get allergenNotRecorded => 'दर्ज नहीं';

  @override
  String get allergenNone => 'कोई नहीं';

  @override
  String get allergenSave => 'सेव करें';

  @override
  String get allergenSaveNone => 'सेव करें: कोई एलर्जन नहीं';

  @override
  String get allergenReset => 'फिर से “दर्ज नहीं” करें';

  @override
  String get allergenResetQuestion =>
      'दर्ज किए गए एलर्जन मिटाएँ? तब आइटम फिर से “दर्ज नहीं” पर होगा।';

  @override
  String get allergenResetBack => 'वापस';

  @override
  String get allergenResetConfirm => 'मिटाएँ';

  @override
  String get allergenBack => 'वापस';

  @override
  String get allergenNameA => 'ग्लूटेन वाला अनाज';

  @override
  String get allergenNameB => 'झींगा, केकड़ा आदि';

  @override
  String get allergenNameC => 'अंडा';

  @override
  String get allergenNameD => 'मछली';

  @override
  String get allergenNameE => 'मूंगफली';

  @override
  String get allergenNameF => 'सोया';

  @override
  String get allergenNameG => 'दूध या लैक्टोज़';

  @override
  String get allergenNameH => 'मेवे (बादाम, अखरोट आदि)';

  @override
  String get allergenNameL => 'सेलेरी';

  @override
  String get allergenNameM => 'सरसों';

  @override
  String get allergenNameN => 'तिल';

  @override
  String get allergenNameO => 'सल्फ़ाइट';

  @override
  String get allergenNameP => 'ल्यूपिन';

  @override
  String get allergenNameR => 'सीप, घोंघे आदि';

  @override
  String get allergenPrint => 'एलर्जन लिस्ट प्रिंट करें';

  @override
  String get allergenPrinted => 'एलर्जन लिस्ट प्रिंट हुई।';

  @override
  String get allergenSoldOutNone =>
      '14 मुख्य एलर्जन में से कोई नहीं (मेनू के अनुसार)';

  @override
  String get allergenSoldOutUnknown => 'एलर्जन दर्ज नहीं';

  @override
  String get stationPrinterSearch => 'प्रिंटर खोजें';

  @override
  String get handOverTable => 'टेबल सौंपें';

  @override
  String get handOverCounter => 'ऑर्डर सौंपें';

  @override
  String get handOverLocked => 'कार्ड पेमेंट बाकी।';

  @override
  String get handOverChef => 'मैनेजर अधिकार';

  @override
  String handOverDone(String name, String to) {
    return '$name अब $to के पास है।';
  }

  @override
  String get handOverFailed => 'यह नहीं हो पाया। कृपया फिर से देखें।';

  @override
  String orderLogHandedOver(String from, String to) {
    return '$from से $to को सौंपा';
  }

  @override
  String get staffCardTitle => 'स्टाफ';

  @override
  String get staffCardAccess => 'भरी टेबल कौन खोल सकता है?';

  @override
  String get staffCardAccessOwn => 'सिर्फ़ ज़िम्मेदार व्यक्ति';

  @override
  String get staffCardLogout => 'हर ऑर्डर के बाद लॉग आउट';

  @override
  String get staffCardLogoutHelp =>
      'ऑर्डर भेजने और पेमेंट लेने के बाद Kassa फिर से PIN माँगेगी।';

  @override
  String get staffCardTipPayout => 'कार्ड वाली टिप कैश में दी जाती है';

  @override
  String get staffCardTipPayoutHelp =>
      'तब हिसाब इसे “कैश जमा करना है” से घटा देता है।';

  @override
  String tablesNotYours(String name, String owner) {
    return '$name $owner के पास है।';
  }

  @override
  String get tablesFilterAll => 'सभी';

  @override
  String get tablesFilterMine => 'मेरी';

  @override
  String get settlementTitle => 'हिसाब';

  @override
  String get settlementMine => 'मेरा हिसाब';

  @override
  String get settlementTotal => 'कुल';

  @override
  String get settlementCardTip => 'कार्ड वाली टिप';

  @override
  String get settlementOpen => 'अभी खुले';

  @override
  String settlementOpenTables(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count टेबल',
      one: '1 टेबल',
    );
    return '$_temp0';
  }

  @override
  String get settlementHandOverAll => 'सब सौंपें';

  @override
  String get settlementPrinted => 'हिसाब प्रिंट हुआ।';

  @override
  String get settlementCashDue => 'कैश जमा करना है';

  @override
  String settlementTipOwed(String amount) {
    return 'आपको अभी $amount टिप और मिलेगी।';
  }

  @override
  String settlementTipOwedFor(String name, String amount) {
    return '$name को अभी $amount टिप और मिलेगी।';
  }

  @override
  String get settlementStaffToday => 'आज का स्टाफ';

  @override
  String handOverAllDone(int count, String to) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count टेबल अब $to के पास हैं।',
      one: '1 टेबल अब $to के पास है।',
    );
    return '$_temp0';
  }

  @override
  String handOverAllSkipped(int n) {
    return '$n नहीं: कार्ड पेमेंट बाकी।';
  }

  @override
  String get setupHandheld => 'हैंडहेल्ड के रूप में जोड़ें';

  @override
  String get setupHandheldHint => 'Kassa के कोड से';

  @override
  String get handheldScanHint =>
      'Kassa पर कोड स्कैन करें: सेटिंग्स, हैंडहेल्ड, हैंडहेल्ड जोड़ें।';

  @override
  String get handheldBack => 'वापस';

  @override
  String get handheldConnecting => 'जुड़ रहा है …';

  @override
  String handheldPaired(String name, int number) {
    return '$name से जुड़ गया। यह डिवाइस हैंडहेल्ड $number है।';
  }

  @override
  String get handheldUnreachable => 'इस वाई-फ़ाई में Kassa नहीं मिल रही।';

  @override
  String get handheldCodeExpired =>
      'यह कोड अब मान्य नहीं है। Kassa पर नया कोड दिखाएँ।';

  @override
  String handheldNeedsVersion(String version) {
    return 'इस हैंडहेल्ड को वर्शन $version चाहिए।';
  }

  @override
  String get handheldCameraDenied =>
      'Kassa को कैमरा इस्तेमाल करने की अनुमति नहीं है।';

  @override
  String get handheldCameraRetry => 'फिर से';

  @override
  String get handheldScanAgain => 'फिर से स्कैन करें';

  @override
  String handheldNumber(int number) {
    return 'हैंडहेल्ड $number';
  }

  @override
  String linkOnline(String name) {
    return '$name से जुड़ा';
  }

  @override
  String get linkConnecting => 'जुड़ रहा है …';

  @override
  String get linkOffline => 'Kassa से कनेक्शन नहीं';

  @override
  String get handheldCardTitle => 'हैंडहेल्ड';

  @override
  String get handheldCardHelp =>
      'वेटर फ़ोन से टेबल पर ऑर्डर लेते हैं। Kassa चालू रहनी चाहिए।';

  @override
  String get handheldCardPair => 'हैंडहेल्ड जोड़ें';

  @override
  String get handheldCardConnected => 'जुड़ा है';

  @override
  String handheldCardLastSeen(String time) {
    return 'आखिरी बार $time बजे';
  }

  @override
  String get handheldCardNeverSeen => 'जुड़ा नहीं';

  @override
  String get handheldCardListenError =>
      'Kassa वाई-फ़ाई पर कनेक्शन नहीं ले पा रही। अभी हैंडहेल्ड नहीं जुड़ रहे।';

  @override
  String get handheldCardRemove => 'हटाएँ';

  @override
  String handheldCardRemoved(int number) {
    return 'हैंडहेल्ड $number हटाया गया।';
  }

  @override
  String handheldCardNowConnected(int number) {
    return 'हैंडहेल्ड $number जुड़ गया।';
  }

  @override
  String get handheldPairHint =>
      'हैंडहेल्ड पर Kassa खोलें, “हैंडहेल्ड के रूप में जोड़ें” पर टैप करें और यह कोड स्कैन करें।';

  @override
  String get handheldPairValid =>
      'यह कोड पाँच मिनट तक और एक ही डिवाइस के लिए मान्य है।';

  @override
  String get handheldPairClose => 'बंद करें';

  @override
  String get handheldPairNoWifi => 'Kassa किसी वाई-फ़ाई से नहीं जुड़ी है।';

  @override
  String get handheldPairExpired => 'कोड की समय-सीमा खत्म हो गई।';

  @override
  String get handheldPairNewCode => 'नया कोड';

  @override
  String get handheldPairFailed => 'कोड नहीं बन सका।';

  @override
  String get handheldPairQr => 'हैंडहेल्ड जोड़ने का QR कोड';

  @override
  String handheldPinPaused(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'बहुत ज़्यादा गलत PIN। $n सेकंड रुकें।',
      one: 'बहुत ज़्यादा गलत PIN। $n सेकंड रुकें।',
    );
    return '$_temp0';
  }

  @override
  String get handheldLogout => 'लॉग आउट';

  @override
  String get handheldCounterNew => 'काउंटर पर ऑर्डर';

  @override
  String handheldSlipMissing(String name) {
    return 'रसोई पर्ची नहीं छपी: $name';
  }

  @override
  String handheldNewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '“नया” में $count आइटम',
      one: '“नया” में 1 आइटम',
    );
    return '$_temp0';
  }

  @override
  String get handheldTabMenu => 'मेनू';

  @override
  String handheldTabOrdered(int count) {
    return 'ऑर्डर हुआ ($count)';
  }

  @override
  String get handheldSending => 'भेजा जा रहा है …';

  @override
  String handheldPlaced(String name) {
    return '$name: ऑर्डर भेजा गया।';
  }

  @override
  String get handheldRefusedMenuChanged =>
      'मेनू बदल गया है। कृपया देखें और फिर से ऑर्डर भेजें।';

  @override
  String handheldRefusedSoldOut(String names) {
    return 'खत्म: $names।';
  }

  @override
  String handheldRefusedNotOnMenu(String names) {
    return 'अब मेनू में नहीं: $names।';
  }

  @override
  String handheldRefusedLocked(String name) {
    return '$name पर कार्ड पेमेंट चल रहा है।';
  }

  @override
  String get handheldRefusedChanged => 'इस टेबल पर कुछ बदल गया है।';

  @override
  String get handheldRefusedFailed =>
      'Kassa इसे सेव नहीं कर पाई। कृपया फिर से करें।';

  @override
  String get handheldRefusedNotAllowed => 'इसकी अनुमति नहीं है।';

  @override
  String get handheldRefusedNoPrinter =>
      'Kassa पर कोई बिल प्रिंटर सेट नहीं है।';

  @override
  String get handheldRefusedNothing => '“नया” में कुछ नहीं है।';

  @override
  String handheldLineRemoved(String name) {
    return '$name हटाया गया।';
  }

  @override
  String handheldRefusedTableTaken(String name) {
    return '$name भरी है।';
  }

  @override
  String get handheldNoAnswer =>
      'Kassa से कोई जवाब नहीं। स्क्रीन पर जो दिख रहा है, वही सही है।';

  @override
  String handheldInterimSent(String name) {
    return '$name का अस्थायी बिल Kassa पर प्रिंट हो रहा है।';
  }

  @override
  String handheldInterimFailed(String name) {
    return '$name का अस्थायी बिल प्रिंट नहीं हुआ।';
  }

  @override
  String get handheldOrderedEmpty => 'अभी कुछ ऑर्डर नहीं हुआ।';

  @override
  String handheldStaleAt(String time) {
    return '$time की स्थिति';
  }

  @override
  String get handheldPlaceWaiting =>
      'अभी रसोई में नहीं गया। Kassa का इंतज़ार …';

  @override
  String get handheldInDoubt =>
      'ऑर्डर पहुँचा या नहीं, यह Kassa के जवाब देते ही पता चलेगा।';

  @override
  String handheldNotPlacedYet(String name) {
    return '$name का ऑर्डर अभी नहीं गया। कृपया फिर से “ऑर्डर भेजें” पर टैप करें।';
  }

  @override
  String handheldCheckIfPlaced(String name) {
    return 'कृपया Kassa पर देखें कि $name का ऑर्डर गया या नहीं।';
  }

  @override
  String get handheldNotFound =>
      'Kassa नहीं मिली। क्या Kassa चालू है और उसी वाई-फ़ाई में है?';

  @override
  String get handheldSearchAgain => 'फिर से खोजें';

  @override
  String get handheldRescan => 'नया स्कैन';

  @override
  String get handheldRemoved => 'यह हैंडहेल्ड अब Kassa पर रजिस्टर नहीं है।';

  @override
  String get handheldTryAgain => 'फिर से कोशिश करें';

  @override
  String get handheldSignInAgain => 'कृपया फिर से लॉग इन करें।';

  @override
  String get handheldRefusedCounting =>
      'Kassa अभी दिन की क्लोज़िंग कर रही है। कृपया थोड़ा रुकें।';

  @override
  String get handheldPayAtRegister => 'कृपया Kassa पर पेमेंट लें।';

  @override
  String get handheldPayTooLittle => 'मिली रकम देय राशि से कम है।';

  @override
  String get handheldPayOpen => 'बाकी';

  @override
  String handheldSplitCount(int chosen, int open) {
    return '$open में से $chosen';
  }

  @override
  String handheldSplitSum(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count आइटम',
      one: '$count आइटम',
    );
    return 'यह बिल: $_temp0';
  }

  @override
  String get handheldSplitLess => 'एक आइटम वापस';

  @override
  String get handheldPayBooking => 'दर्ज हो रहा है …';

  @override
  String get handheldPayWaiting => 'Kassa का इंतज़ार …';

  @override
  String get handheldCardAtRegister => 'कार्ड पेमेंट Kassa पर करें।';

  @override
  String get handheldPaidPrinting => 'बिल Kassa पर प्रिंट हो रहा है।';

  @override
  String get handheldPaidOfflinePrinting =>
      'इंटरनेट नहीं है। बिल Kassa पर प्रिंट हो रहा है।';

  @override
  String get handheldPaidPrintAtRegister => 'कृपया बिल Kassa पर प्रिंट करें।';

  @override
  String get handheldPayNotStored =>
      'हैंडहेल्ड पेमेंट सेव नहीं कर पाया। कृपया Kassa पर पेमेंट लें।';

  @override
  String get handheldPaidScan => 'ग्राहक यह कोड स्कैन करें।';

  @override
  String handheldPaidTitle(String name, int number) {
    return '$name · बिल $number';
  }

  @override
  String handheldPaidDone(String name) {
    return '$name: पेमेंट हुआ।';
  }

  @override
  String get handheldPayInDoubt =>
      'पेमेंट दर्ज हुआ या नहीं, यह Kassa के जवाब देते ही पता चलेगा।';

  @override
  String handheldPayLineSent(String name) {
    return '$name: पेमेंट दर्ज हुआ या नहीं, यह Kassa के जवाब देते ही पता चलेगा।';
  }

  @override
  String handheldPayLinePaid(String name, String change) {
    return '$name: पेमेंट हुआ। वापसी $change';
  }

  @override
  String handheldPayLineNotPaid(String name) {
    return '$name का पेमेंट अभी नहीं हुआ। कृपया फिर से “पूरा करें” दबाएँ।';
  }

  @override
  String handheldPayLineCheck(String name) {
    return 'कृपया Kassa पर देखें कि $name का पेमेंट हुआ या नहीं।';
  }

  @override
  String get handheldPayLineShow => 'बिल दिखाएँ';

  @override
  String get handheldPayLineOk => 'ठीक है';

  @override
  String handheldPayLineMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+ $count और',
      one: '+ $count और',
    );
    return '$_temp0';
  }

  @override
  String get handheldSettlementReload => 'फिर से लोड करें';

  @override
  String get handheldSettlementNoAnswer => 'Kassa से कोई जवाब नहीं।';

  @override
  String get handheldSettlementPrinting => 'हिसाब Kassa पर प्रिंट हो रहा है।';

  @override
  String settingsVersionImbiss(String version) {
    return 'Kassa Imbiss वर्शन $version';
  }

  @override
  String settingsVersionGastro(String version) {
    return 'Kassa Gastro वर्शन $version';
  }

  @override
  String get stockTitle => 'स्टॉक';

  @override
  String get stockViewStock => 'मौजूदा स्टॉक';

  @override
  String get stockViewShopping => 'फिर से खरीदें';

  @override
  String stockViewShoppingCount(int count) {
    return 'फिर से खरीदें ($count)';
  }

  @override
  String get stockViewRecipes => 'रेसिपी';

  @override
  String get stockNew => 'नया स्टॉक आइटम';

  @override
  String get stockNewTitle => 'आइटम का नाम';

  @override
  String get stockNext => 'आगे';

  @override
  String get stockUnitTitle => 'इकाई';

  @override
  String get stockUnitQuestion => 'यह आइटम कैसे गिना जाता है?';

  @override
  String get stockUnitPiece => 'पीस';

  @override
  String get stockUnitPieceHelp => 'रोटी, कैन, बोतलें';

  @override
  String get stockUnitKg => 'किलोग्राम';

  @override
  String get stockUnitKgHelp => 'मीट, सलाद, चावल (रेसिपी g में)';

  @override
  String get stockUnitLiter => 'लीटर';

  @override
  String get stockUnitLiterHelp => 'सॉस, तेल (रेसिपी ml में)';

  @override
  String get stockSymbolPiece => 'पीस';

  @override
  String get stockEmptyTitle => 'अभी कोई स्टॉक आइटम नहीं';

  @override
  String get stockEmptyBody =>
      'सामग्री और ड्रिंक्स जोड़ें। फिर हर बिक्री रेसिपी के हिसाब से उन्हें घटाती है।';

  @override
  String get stockStatusEmpty => 'खत्म';

  @override
  String get stockStatusLow => 'कम है';

  @override
  String get stockDelivery => 'डिलीवरी';

  @override
  String get stockCounted => 'गिना गया';

  @override
  String get stockWaste => 'फेंका गया';

  @override
  String get stockEntryDelivery => 'कितना आया?';

  @override
  String get stockEntryCount => 'कितना है?';

  @override
  String get stockEntryWaste => 'कितना गया?';

  @override
  String stockCountHelp(String amount) {
    return 'अब तक: $amount';
  }

  @override
  String get stockMin => 'न्यूनतम स्टॉक';

  @override
  String get stockMinHelp =>
      'स्टॉक इससे कम हो तो आइटम खरीदारी की लिस्ट में आ जाता है।';

  @override
  String get stockTarget => 'यहाँ तक भरें';

  @override
  String get stockTargetHelp =>
      'खरीदारी के बाद इतना होना चाहिए। खाली हो तो न्यूनतम स्टॉक का दोगुना।';

  @override
  String get stockPack => 'पैक साइज़';

  @override
  String get stockPackHelp =>
      'एक क्रेट या पैक में इतना होता है। खरीदारी की लिस्ट पूरे पैक तक राउंड करती है।';

  @override
  String get stockNotSet => 'सेट नहीं';

  @override
  String get stockUnitLocked => 'पहली एंट्री के बाद इकाई बदली नहीं जा सकती।';

  @override
  String get stockUsedIn => 'इसमें इस्तेमाल';

  @override
  String get stockUsedNowhere => 'अभी किसी रेसिपी में नहीं।';

  @override
  String get stockRemove => 'आइटम हटाएँ';

  @override
  String stockRemoved(String name) {
    return '$name हटाया गया।';
  }

  @override
  String get stockRename => 'नाम बदलें';

  @override
  String stockDeliveredToast(String name, String amount) {
    return '$name: $amount डिलीवर हुआ।';
  }

  @override
  String stockCountedToast(String name, String amount) {
    return '$name: $amount गिना गया।';
  }

  @override
  String stockWasteToast(String name, String amount) {
    return '$name: $amount फेंका गया।';
  }

  @override
  String get stockShoppingEmpty => 'सब कुछ है।';

  @override
  String get stockShoppingEmptyBody => 'कुछ भी न्यूनतम स्टॉक से कम नहीं है।';

  @override
  String stockShoppingStock(String amount) {
    return 'मौजूद $amount';
  }

  @override
  String stockShoppingBuy(String amount) {
    return 'खरीदें: $amount';
  }

  @override
  String get stockShoppingNoAmount => 'मात्रा तय करें';

  @override
  String get stockDelivered => 'आ गया';

  @override
  String get stockPrint => 'खरीदारी की लिस्ट प्रिंट करें';

  @override
  String get stockPrinted => 'खरीदारी की लिस्ट प्रिंट हुई।';

  @override
  String get stockRecipeOptions => 'विकल्प';

  @override
  String get stockRecipeNone => 'कोई रेसिपी नहीं';

  @override
  String get stockRecipeNothing => 'यहाँ कुछ नहीं';

  @override
  String get stockRecipeNothingBody => 'आइटम, आइटम सेक्शन में जोड़ें।';

  @override
  String get stockCountSelf => 'खुद गिना जाए';

  @override
  String get stockCountSelfHelp =>
      'ड्रिंक्स के लिए: हर बिका पीस 1 पीस घटाता है।';

  @override
  String stockCountSelfCategory(int count) {
    return 'पूरी कैटेगरी खुद गिनी जाए ($count)';
  }

  @override
  String stockCountSelfDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count स्टॉक आइटम जोड़े गए।',
      one: '$count स्टॉक आइटम जोड़ा गया।',
    );
    return '$_temp0';
  }

  @override
  String get stockRecipeItemHint => 'हर बिक्री पर घटाया जाता है।';

  @override
  String get stockRecipeOptionHint => 'यह विकल्प चुनने पर घटाया जाता है।';

  @override
  String get stockAddIngredient => 'सामग्री जोड़ें';

  @override
  String get stockPickTitle => 'कौन सा आइटम?';

  @override
  String get stockPickEmpty => 'सभी आइटम पहले से रेसिपी में हैं।';

  @override
  String stockEntryRecipe(String name) {
    return '$name के हर हिस्से में मात्रा';
  }

  @override
  String stockIngredientRemove(String name) {
    return '$name हटाएँ';
  }

  @override
  String stockIngredientRemoved(String name) {
    return '$name रेसिपी से हटाया गया।';
  }
}
