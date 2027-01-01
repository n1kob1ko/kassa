// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'l10n.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class L10nAr extends L10n {
  L10nAr([String locale = 'ar']) : super(locale);

  @override
  String get languageSectionTitle => 'اللغة';

  @override
  String get languageSheetTitle => 'اللغة';

  @override
  String get languageChangeLabel => 'تغيير اللغة';

  @override
  String get loginTitle => 'أدخل رمز PIN';

  @override
  String get loginHint => 'لكل شخص رمز PIN خاص به';

  @override
  String get loginWrongPin => 'رمز PIN هذا غير مسجَّل.';

  @override
  String get loginFailed => 'لم ينجح ذلك. يرجى المحاولة مرة أخرى.';

  @override
  String loginDigitsEntered(int filled) {
    return 'تم إدخال $filled من 4 أرقام';
  }

  @override
  String get shellTabKassa => 'البيع';

  @override
  String get shellTabBons => 'الفواتير';

  @override
  String get shellTabOverview => 'نظرة عامة';

  @override
  String get shellTabItems => 'الأصناف';

  @override
  String get shellTabClose => 'الإقفال';

  @override
  String get shellOffline => 'لا يوجد إنترنت. البيع نقدًا مستمر.';

  @override
  String shellSwitchStaff(String name) {
    return 'تبديل الموظف، المسجَّل حاليًا: $name';
  }

  @override
  String get shellSettings => 'الإعدادات';

  @override
  String get uiUndo => 'تراجع';

  @override
  String get uiKeypadComma => 'فاصلة';

  @override
  String get uiKeypadDot => 'نقطة';

  @override
  String get uiKeypadDelete => 'حذف آخر رقم';

  @override
  String get uiReceiptQr => 'رمز QR للفاتورة';

  @override
  String get uiListSeparator => '، ';

  @override
  String kassaItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count صنف',
      many: '$count صنفًا',
      few: '$count أصناف',
      two: 'صنفان',
      one: 'صنف واحد',
      zero: 'لا أصناف',
    );
    return '$_temp0';
  }

  @override
  String kassaCategoryLabel(String name, String items) {
    return '$name، $items';
  }

  @override
  String get kassaFavorites => 'المفضلة';

  @override
  String get kassaWithImages => 'مع الصور';

  @override
  String get kassaCompact => 'مضغوط';

  @override
  String get kassaPlusDeposit => '+ تأمين';

  @override
  String get kassaNotForSale => 'غير متاح للبيع';

  @override
  String kassaOnReceipt(int count) {
    return '$count في الفاتورة';
  }

  @override
  String get kassaTagVegan => 'نباتي';

  @override
  String get kassaTagSpicy => 'حار';

  @override
  String kassaOneLess(String name) {
    return 'إنقاص واحد: $name';
  }

  @override
  String kassaOneMore(String name) {
    return 'إضافة واحد: $name';
  }

  @override
  String get kassaReceipt => 'الفاتورة';

  @override
  String get kassaClearCart => 'مسح الفاتورة';

  @override
  String get kassaCartCleared => 'تم مسح الفاتورة';

  @override
  String get kassaEmptyTitle => 'لا توجد أصناف بعد';

  @override
  String get kassaEmptyHint =>
      'اضغط على صنف. كل ضغطة تضيفه مرة واحدة إلى الفاتورة.';

  @override
  String get kassaTotal => 'الإجمالي';

  @override
  String kassaDepositIncluded(String amount) {
    return 'منها تأمين $amount';
  }

  @override
  String kassaTaxIncluded(String amount) {
    return 'شامل الضريبة $amount';
  }

  @override
  String get kassaCash => 'نقدًا';

  @override
  String get kassaCard => 'بطاقة';

  @override
  String get kassaCardNotSetUp => 'غير مُعدّة';

  @override
  String get kassaCardLoggedOut => 'غير مسجَّلة';

  @override
  String get kassaCardNoInternet => 'لا إنترنت';

  @override
  String kassaCardFrom(String amount) {
    return 'من $amount';
  }

  @override
  String get kassaCancel => 'إلغاء';

  @override
  String get kassaAddToReceipt => 'أضف إلى الفاتورة';

  @override
  String kassaStillToChoose(String groups) {
    return 'يجب اختيار: $groups';
  }

  @override
  String get kassaPickOne => 'اختيار واحد';

  @override
  String get kassaAtMostOne => 'واحد على الأكثر';

  @override
  String kassaAtLeast(int min) {
    return '$min على الأقل';
  }

  @override
  String kassaUpTo(int max) {
    return 'حتى $max';
  }

  @override
  String get kassaPleaseChoose => 'يرجى الاختيار';

  @override
  String kassaChosenCount(int count) {
    return 'تم اختيار $count';
  }

  @override
  String kassaOptionChosen(String name) {
    return '$name، تم اختياره';
  }

  @override
  String get kassaPayCashTitle => 'الدفع نقدًا';

  @override
  String get kassaBackToReceipt => 'العودة إلى الفاتورة';

  @override
  String get kassaAmountDue => 'المبلغ المطلوب';

  @override
  String get kassaGiven => 'المبلغ المستلم';

  @override
  String get kassaExact => 'بالضبط';

  @override
  String get kassaOtherAmount => 'مبلغ آخر';

  @override
  String get kassaShowSuggestions => 'عرض الاقتراحات';

  @override
  String get kassaStillMissing => 'المتبقي';

  @override
  String get kassaChange => 'الباقي';

  @override
  String get kassaSaveFailed => 'تعذّر حفظ الفاتورة. يرجى المحاولة مرة أخرى.';

  @override
  String get kassaFinish => 'إتمام';

  @override
  String get kassaFinishAndPrint => 'إتمام وطباعة الفاتورة';

  @override
  String get kassaWaitingForCard => 'في انتظار البطاقة';

  @override
  String get kassaCardHint => 'يقرّب العميل البطاقة أو الهاتف من الجهاز.';

  @override
  String get kassaPaid => 'تم الدفع';

  @override
  String kassaReceiptNumber(int number) {
    return 'رقم الفاتورة $number';
  }

  @override
  String get kassaPaidExact => 'تم الدفع بالمبلغ المضبوط';

  @override
  String get kassaGiveChange => 'أعطِ الباقي';

  @override
  String get kassaGiveChangeFromDrawer => 'أعطِ الباقي من الدرج';

  @override
  String get kassaPaidByCard => 'تم الدفع بالبطاقة';

  @override
  String get kassaNextCustomer => 'العميل التالي';

  @override
  String get kassaPrinting => 'جارٍ طباعة الفاتورة…';

  @override
  String get kassaPrinted => 'تمت طباعة الفاتورة';

  @override
  String get kassaPrintAgain => 'إعادة الطباعة';

  @override
  String get cardAlreadyRunning => 'هناك دفع بالبطاقة قيد التنفيذ.';

  @override
  String get cardEmptyReceipt => 'الفاتورة فارغة.';

  @override
  String cardMinimum(String amount) {
    return 'الدفع بالبطاقة يبدأ من $amount.';
  }

  @override
  String get cardNotStarted => 'تعذّر بدء الدفع بالبطاقة.';

  @override
  String get cardDeclined => 'لم يكتمل الدفع بالبطاقة.';

  @override
  String get cardCancelled => 'تم إلغاء الدفع بالبطاقة.';

  @override
  String get cardNoInternet => 'لا يوجد إنترنت. الدفع بالبطاقة غير ممكن الآن.';

  @override
  String get cardNotLoggedIn =>
      'SumUp غير مسجَّل الدخول. يرجى تسجيل الدخول من الإعدادات.';

  @override
  String get cardNoReader =>
      'لا يوجد قارئ بطاقات متصل. يرجى توصيله من الإعدادات.';

  @override
  String get cardPermission => 'يحتاج Kassa إلى إذن البلوتوث والموقع.';

  @override
  String get cardFailed => 'فشل الدفع بالبطاقة.';

  @override
  String cardFailedDetail(String detail) {
    return 'فشل الدفع بالبطاقة. ($detail)';
  }

  @override
  String get printNotSetUp => 'لم يتم إعداد طابعة الفواتير.';

  @override
  String get printUnreachable => 'الطابعة غير جاهزة. هل هي مشغّلة ومتصلة؟';

  @override
  String get printNoPermission =>
      'لا يُسمح لـ Kassa باستخدام الطابعة. يرجى منح الإذن.';

  @override
  String get printPaperOut => 'الطابعة غير جاهزة. نفد الورق.';

  @override
  String get printCoverOpen => 'الطابعة غير جاهزة. الغطاء مفتوح.';

  @override
  String get printTimeout => 'الطابعة غير جاهزة. لا تستجيب.';

  @override
  String outageTitle(String since) {
    return 'التوقيع معطّل منذ $since';
  }

  @override
  String get outageSellOn => 'يمكنك مواصلة البيع كالمعتاد.';

  @override
  String get outageKeepsWorking => 'يستمر Kassa في العمل. يرجى إبلاغ المدير.';

  @override
  String get outageRejected =>
      'رفضت A-Trust بيانات الدخول. يرجى استدعاء المدير.';

  @override
  String get outageNotYet => 'لا يعمل بعد.';

  @override
  String get outageBack => 'عاد التوقيع للعمل.';

  @override
  String get outageRetry => 'إعادة الفحص';

  @override
  String get outageRepin => 'إعادة إدخال رمز PIN';

  @override
  String get unclearTitle => 'هل نجح هذا الدفع بالبطاقة؟';

  @override
  String unclearStarted(String time, String name) {
    return 'بدأه $name الساعة $time';
  }

  @override
  String unclearMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'و$count صنف آخر',
      many: 'و$count صنفًا آخر',
      few: 'و$count أصناف أخرى',
      two: 'وصنفان آخران',
      one: 'وصنف آخر',
      zero: 'و$count أصناف أخرى',
    );
    return '$_temp0';
  }

  @override
  String unclearNoAnswer(String amount, String time) {
    return 'لم يتلقَّ Kassa ردًا من SumUp. تحقّق في تطبيق SumUp ضمن «المبيعات» مما إذا كان مبلغ $amount قد وصل الساعة $time.';
  }

  @override
  String get unclearUnreadable =>
      'لم يعد بالإمكان إنشاء الفاتورة لأن قائمة الطعام تغيّرت. اختر «لا». إذا وصل المبلغ إلى SumUp، فأعِده من تطبيق SumUp واقبض من جديد.';

  @override
  String get unclearFailed => 'لم ينجح ذلك. يرجى المحاولة مرة أخرى.';

  @override
  String get unclearYes => 'نعم، وصل';

  @override
  String get unclearNo => 'لا، لم يصل';

  @override
  String get unclearEffectPaidPrint =>
      'يسجّل Kassa الفاتورة كدفع بالبطاقة ويطبعها.';

  @override
  String get unclearEffectPaid => 'يسجّل Kassa الفاتورة كدفع بالبطاقة.';

  @override
  String get unclearEffectRestore =>
      'يتجاهل Kassa الدفع ويعيد الأصناف إلى الفاتورة.';

  @override
  String get unclearEffectDiscard =>
      'يتجاهل Kassa الدفع. تبقى الفاتورة الحالية كما هي.';

  @override
  String get unclearConfirm => 'تأكيد';

  @override
  String get unclearBack => 'رجوع';

  @override
  String get dateMonthJanuary => 'يناير';

  @override
  String get dateMonthFebruary => 'فبراير';

  @override
  String get dateMonthMarch => 'مارس';

  @override
  String get dateMonthApril => 'أبريل';

  @override
  String get dateMonthMay => 'مايو';

  @override
  String get dateMonthJune => 'يونيو';

  @override
  String get dateMonthJuly => 'يوليو';

  @override
  String get dateMonthAugust => 'أغسطس';

  @override
  String get dateMonthSeptember => 'سبتمبر';

  @override
  String get dateMonthOctober => 'أكتوبر';

  @override
  String get dateMonthNovember => 'نوفمبر';

  @override
  String get dateMonthDecember => 'ديسمبر';

  @override
  String get dateWeekdayMonday => 'الاثنين';

  @override
  String get dateWeekdayTuesday => 'الثلاثاء';

  @override
  String get dateWeekdayWednesday => 'الأربعاء';

  @override
  String get dateWeekdayThursday => 'الخميس';

  @override
  String get dateWeekdayFriday => 'الجمعة';

  @override
  String get dateWeekdaySaturday => 'السبت';

  @override
  String get dateWeekdaySunday => 'الأحد';

  @override
  String get dateWeekdayShortMonday => 'الاثنين';

  @override
  String get dateWeekdayShortTuesday => 'الثلاثاء';

  @override
  String get dateWeekdayShortWednesday => 'الأربعاء';

  @override
  String get dateWeekdayShortThursday => 'الخميس';

  @override
  String get dateWeekdayShortFriday => 'الجمعة';

  @override
  String get dateWeekdayShortSaturday => 'السبت';

  @override
  String get dateWeekdayShortSunday => 'الأحد';

  @override
  String dateWeekdayDayMonth(String weekday, int day, String month) {
    return '$weekday، $day $month';
  }

  @override
  String get bonsTitle => 'الفواتير';

  @override
  String bonsToday(String day) {
    return 'اليوم، $day';
  }

  @override
  String bonsDayLabel(String weekday, int day, String month) {
    return '$weekday، $day $month';
  }

  @override
  String get bonsChooseDay => 'اختر اليوم';

  @override
  String get bonsNoneThatDay => 'لا توجد إيصالات في هذا اليوم.';

  @override
  String get bonsNoneToday => 'لا توجد فواتير اليوم بعد.';

  @override
  String get bonsNoneForFilter => 'لا توجد فواتير بهذا التصنيف.';

  @override
  String get bonsFilterAll => 'الكل';

  @override
  String get bonsCash => 'نقدًا';

  @override
  String get bonsCard => 'بطاقة';

  @override
  String get bonsCashAndCard => 'نقدًا + بطاقة';

  @override
  String get bonsVoided => 'ملغاة';

  @override
  String get bonsVoidReceipt => 'إلغاء';

  @override
  String get bonsKindStart => 'فاتورة البدء';

  @override
  String get bonsKindMonth => 'فاتورة شهرية';

  @override
  String get bonsKindYear => 'فاتورة سنوية';

  @override
  String get bonsKindZero => 'فاتورة صفرية';

  @override
  String get bonsKindCollective => 'فاتورة مجمعة';

  @override
  String get bonsKindClosing => 'الفاتورة الختامية';

  @override
  String bonsNumberShort(int number) {
    return 'رقم $number';
  }

  @override
  String get bonsPrint => 'طباعة';

  @override
  String get bonsVoid => 'إلغاء';

  @override
  String get bonsNothingSelected => 'اضغط على فاتورة لعرضها.';

  @override
  String bonsTime(String time) {
    return '$time';
  }

  @override
  String get bonsDeposit => 'تأمين';

  @override
  String bonsTaxRate(int percent) {
    return 'ضريبة $percent %';
  }

  @override
  String get bonsPayment => 'الدفع';

  @override
  String bonsVoidOf(String number) {
    return 'إلغاء الفاتورة رقم $number';
  }

  @override
  String bonsVoidedBy(String name) {
    return 'ألغاها $name';
  }

  @override
  String bonsCreatedBy(String name) {
    return 'أنشأها $name';
  }

  @override
  String bonsRungUpBy(String name) {
    return 'سجّلها $name';
  }

  @override
  String get bonsVoidedNotCounted =>
      'ملغاة. لا تُحتسب هذه الفاتورة في الإيرادات.';

  @override
  String bonsVoidedByNotCounted(String name) {
    return 'ألغاها $name. لا تُحتسب هذه الفاتورة في الإيرادات.';
  }

  @override
  String bonsCashBoxId(String id) {
    return 'معرّف الصندوق $id';
  }

  @override
  String get bonsTestReceipt => 'فاتورة تجريبية';

  @override
  String get bonsDeviceFailed => 'تعطّل جهاز الأمان';

  @override
  String get bonsOutageTitle => 'تعطّل جهاز الأمان';

  @override
  String bonsOutageStart(String number, String time) {
    return 'البداية: الفاتورة رقم $number، $time';
  }

  @override
  String bonsOutageEnd(String number, String time) {
    return 'النهاية: الفاتورة رقم $number، $time';
  }

  @override
  String bonsOutageCount(String count) {
    return 'فواتير بلا توقيع: $count';
  }

  @override
  String get bonsProbeSignature => 'فاتورة تجريبية بتوقيع تجريبي.';

  @override
  String get bonsQrOnPaper => 'رمز QR موجود أيضًا على الفاتورة المطبوعة.';

  @override
  String get bonsVoidFailed => 'تعذّر حفظ الإلغاء. يرجى المحاولة مرة أخرى.';

  @override
  String get bonsVoidOlderThanProbe =>
      'هذه الفاتورة أقدم من التوقيع التجريبي ولا يمكن إلغاؤها.';

  @override
  String get bonsVoidFromTestTime =>
      'هذه الفاتورة من فترة التجربة ولا يمكن إلغاؤها.';

  @override
  String bonsVoidQuestion(int number) {
    return 'هل تريد إلغاء الفاتورة رقم $number؟';
  }

  @override
  String bonsVoidCashBack(String amount) {
    return 'تُعيد $amount نقدًا.';
  }

  @override
  String get bonsVoidCardHint =>
      'لا يُعاد المبلغ تلقائيًا. يرجى استرداد الدفعة في تطبيق SumUp.';

  @override
  String get bonsVoidConfirmCard => 'إلغاء، وسأسترد المبلغ في SumUp';

  @override
  String get bonsVoidConfirm => 'نعم، إلغاء';

  @override
  String get itemsTitle => 'الأصناف';

  @override
  String get itemsWithChoice => 'مع خيارات';

  @override
  String itemsPlusDeposit(String amount) {
    return 'زائد $amount تأمين';
  }

  @override
  String get itemsColumnItem => 'الصنف';

  @override
  String get itemsPrice => 'السعر';

  @override
  String get itemsFavorite => 'مفضل';

  @override
  String get itemsInSale => 'متاح للبيع';

  @override
  String itemsFavoriteRemove(String name) {
    return 'إزالة $name من المفضلة';
  }

  @override
  String itemsFavoriteAdd(String name) {
    return 'إضافة $name إلى المفضلة';
  }

  @override
  String itemsInSaleLabel(String name) {
    return '$name متاح للبيع';
  }

  @override
  String get itemsChangePrice => 'تغيير السعر';

  @override
  String itemsDepositToggle(String amount) {
    return 'تأمين $amount';
  }

  @override
  String get itemsVegan => 'نباتي';

  @override
  String get itemsSpicy => 'حار';

  @override
  String get itemsTaxRate => 'نسبة الضريبة';

  @override
  String get itemsChoiceWhenRinging => 'الخيارات عند التسجيل';

  @override
  String itemsChoiceGroups(String groups) {
    return '$groups.';
  }

  @override
  String get itemsWriteFailed => 'لم ينجح ذلك. يرجى المحاولة مرة أخرى.';

  @override
  String itemsNewPrice(String amount) {
    return 'السعر الجديد، الحالي $amount';
  }

  @override
  String get itemsApply => 'تطبيق';

  @override
  String get itemsNewItem => 'صنف جديد';

  @override
  String get itemsNewCategory => 'فئة';

  @override
  String get itemsEditCategory => 'تعديل الفئة';

  @override
  String get itemsName => 'الاسم';

  @override
  String get itemsSave => 'حفظ';

  @override
  String get itemsCreate => 'إضافة';

  @override
  String get itemsNext => 'التالي';

  @override
  String get itemsChangeName => 'تغيير الاسم';

  @override
  String get itemsCategory => 'الفئة';

  @override
  String get itemsRemove => 'إزالة الصنف';

  @override
  String itemsRemoved(String name) {
    return 'تمت إزالة $name';
  }

  @override
  String itemsRemovedList(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'أصناف تمت إزالتها ($count)',
      many: 'أصناف تمت إزالتها ($count)',
      few: 'أصناف تمت إزالتها ($count)',
      two: 'صنفان تمت إزالتهما (2)',
      one: 'صنف تمت إزالته (1)',
      zero: 'أصناف تمت إزالتها (0)',
    );
    return '$_temp0';
  }

  @override
  String get itemsRestore => 'استعادة';

  @override
  String get itemsMoveTitle => 'إلى أي فئة؟';

  @override
  String get categorySheetNewTitle => 'فئة جديدة';

  @override
  String get categorySheetEditTitle => 'تعديل الفئة';

  @override
  String get categoryTicketTo => 'تذهب الورقة إلى';

  @override
  String get categoryTicketToHint =>
      'ينطبق على هذه الكاشيرة. يمكن تغييره أيضًا في الإعدادات تحت المطبخ.';

  @override
  String get categoryRemove => 'إزالة الفئة';

  @override
  String categoryRemoveBlocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'لا يزال فيها $count صنف. يمكن إزالة الفئة عندما تصبح فارغة.',
      many: 'لا يزال فيها $count صنفًا. يمكن إزالة الفئة عندما تصبح فارغة.',
      few: 'لا يزال فيها $count أصناف. يمكن إزالة الفئة عندما تصبح فارغة.',
      two: 'لا يزال فيها صنفان. يمكن إزالة الفئة عندما تصبح فارغة.',
      one: 'لا يزال فيها صنف واحد. يمكن إزالة الفئة عندما تصبح فارغة.',
      zero: 'لا أصناف فيها.',
    );
    return '$_temp0';
  }

  @override
  String categoryRemoved(String name) {
    return 'تمت إزالة $name';
  }

  @override
  String get overviewTitle => 'نظرة عامة';

  @override
  String get overviewRangeToday => 'اليوم';

  @override
  String get overviewRange7 => '7 أيام';

  @override
  String get overviewRange30 => '30 يومًا';

  @override
  String get overviewLast7 => 'آخر 7 أيام';

  @override
  String get overviewLast30 => 'آخر 30 يومًا';

  @override
  String overviewHourRange(int from, int to) {
    return '$from:00–$to:00';
  }

  @override
  String overviewSameAsWeekday(String weekday) {
    return 'مثل $weekday الماضي';
  }

  @override
  String overviewMoreThanWeekday(int percent, String weekday) {
    return 'أكثر بنسبة $percent % من $weekday الماضي';
  }

  @override
  String overviewLessThanWeekday(int percent, String weekday) {
    return 'أقل بنسبة $percent % من $weekday الماضي';
  }

  @override
  String overviewSameAsDaysBefore(int days) {
    return 'مثل الأيام الـ $days السابقة';
  }

  @override
  String overviewMoreThanDaysBefore(int percent, int days) {
    return 'أكثر بنسبة $percent % من الأيام الـ $days السابقة';
  }

  @override
  String overviewLessThanDaysBefore(int percent, int days) {
    return 'أقل بنسبة $percent % من الأيام الـ $days السابقة';
  }

  @override
  String get overviewRevenue => 'الإيرادات';

  @override
  String get overviewReceipts => 'الفواتير';

  @override
  String get overviewPerReceipt => 'لكل فاتورة';

  @override
  String get overviewVoids => 'الإلغاءات';

  @override
  String get overviewPerHour => 'الإيرادات لكل ساعة';

  @override
  String get overviewPerDay => 'الإيرادات لكل يوم';

  @override
  String get overviewNoneInRange => 'لا توجد فواتير في هذه الفترة بعد.';

  @override
  String overviewBarLabel(String label, String amount) {
    return '$label، $amount';
  }

  @override
  String get overviewLoadFailed => 'تعذّر تحميل الأرقام.';

  @override
  String get overviewRetry => 'حاول مرة أخرى';

  @override
  String get overviewPayments => 'طرق الدفع';

  @override
  String get overviewNoReceipts => 'لا توجد فواتير بعد.';

  @override
  String get overviewTopItems => 'الأكثر مبيعًا';

  @override
  String get overviewByCategory => 'حسب الفئة';

  @override
  String closeClockTime(String time) {
    return '$time';
  }

  @override
  String closeBonCount(int count, String formatted) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$formatted فاتورة',
      many: '$formatted فاتورة',
      few: '$formatted فواتير',
      two: 'فاتورتان',
      one: 'فاتورة واحدة',
      zero: '$formatted فاتورة',
    );
    return '$_temp0';
  }

  @override
  String get closeReasonBank => 'البنك';

  @override
  String get closeReasonPurchase => 'مشتريات';

  @override
  String get closeReasonChange => 'الفكة';

  @override
  String get closeReasonOther => 'أخرى';

  @override
  String get closeCashIn => 'إيداع نقد';

  @override
  String get closeCashOut => 'سحب نقد';

  @override
  String get closeCloseSheet => 'إغلاق';

  @override
  String get closeAmount => 'المبلغ';

  @override
  String get closeReason => 'السبب';

  @override
  String get closeSaveCashIn => 'حفظ الإيداع';

  @override
  String get closeSaveCashOut => 'حفظ السحب';

  @override
  String get closeFloatTitle => 'الفكة';

  @override
  String get closeFloatQuestionDrawer => 'كم كانت الفكة في الدرج صباحًا؟';

  @override
  String get closeFloatQuestion => 'كم كانت الفكة صباحًا؟';

  @override
  String get closeSaveFloat => 'حفظ الفكة';

  @override
  String get closeNothingTyped => 'لم يُدخل شيء بعد';

  @override
  String get closeExact => 'مطابق تمامًا';

  @override
  String get closeMissing => 'ناقص';

  @override
  String get closeTooMuchDrawer => 'زيادة في الدرج';

  @override
  String get closeTooMuchCash => 'زيادة في النقد';

  @override
  String get closeCountDrawer => 'عدّ درج النقود';

  @override
  String get closeCountCash => 'عدّ النقد';

  @override
  String closeStep(int step, int total) {
    return 'الخطوة $step من $total';
  }

  @override
  String get closeExpectedDrawer => 'المتوقع في الدرج';

  @override
  String get closeExpectedCash => 'النقد المتوقع';

  @override
  String get closeCounted => 'المعدود';

  @override
  String get closeNext => 'التالي';

  @override
  String get closeLeaveInDrawer => 'الإبقاء في الدرج';

  @override
  String get closeFloatForTomorrow => 'فكة الغد';

  @override
  String get closeDifferenceToExpected => 'الفرق عن المتوقع';

  @override
  String get closeLeaveQuestionDrawer => 'كم يبقى في الدرج كفكة؟';

  @override
  String get closeLeaveQuestion => 'كم يبقى كفكة؟';

  @override
  String get closeMoreThanCounted => 'لا يمكن إبقاء أكثر من المبلغ المعدود.';

  @override
  String get closeYouTakeOut => 'تسحب';

  @override
  String get closeBack => 'رجوع';

  @override
  String get closeCloseDay => 'إقفال اليوم';

  @override
  String get closeDayClosed => 'تم إقفال اليوم';

  @override
  String get closeDayIsClosed => 'تم إقفال اليوم.';

  @override
  String get closeNoOpenDay => 'لا يوجد يوم مفتوح.';

  @override
  String get closeNextDayStarts => 'يبدأ اليوم التالي مع أول فاتورة.';

  @override
  String closeTakenOut(String amount) {
    return 'المسحوب: $amount';
  }

  @override
  String closeTomorrowDrawer(String amount) {
    return 'غدًا سيكون في الدرج $amount فكة.';
  }

  @override
  String closeTomorrow(String amount) {
    return 'غدًا ستكون هناك $amount فكة.';
  }

  @override
  String closeClosedBy(String name, String time) {
    return 'أقفله $name الساعة $time';
  }

  @override
  String get closePrintReport => 'طباعة التقرير';

  @override
  String get closeToKassa => 'العودة إلى البيع';

  @override
  String get closeReportPrinted => 'تمت طباعة التقرير.';

  @override
  String get closeTitle => 'إقفال اليوم';

  @override
  String get closeDay => 'اليوم';

  @override
  String get closeMonth => 'الشهر';

  @override
  String get closePastDays => 'الأيام السابقة';

  @override
  String get closePastDaysNone => 'لا يوجد يوم مُقفل بعد.';

  @override
  String get closePastDaysMore => 'عرض الأيام الأقدم';

  @override
  String get closeClosedPill => 'مُقفل';

  @override
  String get closeLoadFailed => 'لم ينجح ذلك. يرجى فتح هذا القسم مرة أخرى.';

  @override
  String get closeDrawer => 'درج النقود';

  @override
  String get closeCash => 'النقد';

  @override
  String get closeFloatMorning => 'فكة الصباح';

  @override
  String get closeStillOpen => 'لم يُحدد بعد';

  @override
  String get closeCashTakings => 'المقبوضات النقدية';

  @override
  String closeDeposited(String reason) {
    return 'إيداع: $reason';
  }

  @override
  String closeWithdrawn(String reason) {
    return 'سحب: $reason';
  }

  @override
  String get closeDifference => 'الفرق';

  @override
  String get closeIncome => 'المقبوضات';

  @override
  String get closeTotal => 'الإجمالي';

  @override
  String get closeTax => 'الضريبة';

  @override
  String get closeRevenue => 'الإيرادات';

  @override
  String get closeOfWhichVat => 'منها الضريبة';

  @override
  String closeVatRate(int percent) {
    return 'الضريبة $percent %';
  }

  @override
  String get closeDepositNoVat => 'التأمين، بدون ضريبة';

  @override
  String get closeForgotten => 'لم يُقفل اليوم الأخير بعد.';

  @override
  String get closeNow => 'الإقفال الآن';

  @override
  String get dateMonthShortJanuary => 'يناير';

  @override
  String get dateMonthShortFebruary => 'فبراير';

  @override
  String get dateMonthShortMarch => 'مارس';

  @override
  String get dateMonthShortApril => 'أبريل';

  @override
  String get dateMonthShortMay => 'مايو';

  @override
  String get dateMonthShortJune => 'يونيو';

  @override
  String get dateMonthShortJuly => 'يوليو';

  @override
  String get dateMonthShortAugust => 'أغسطس';

  @override
  String get dateMonthShortSeptember => 'سبتمبر';

  @override
  String get dateMonthShortOctober => 'أكتوبر';

  @override
  String get dateMonthShortNovember => 'نوفمبر';

  @override
  String get dateMonthShortDecember => 'ديسمبر';

  @override
  String closeMonthYear(String month, int year) {
    return '$month $year';
  }

  @override
  String closePeriodSameYear(String from, String to, int year) {
    return '$from إلى $to $year';
  }

  @override
  String closePeriodTwoYears(String from, String to) {
    return '$from إلى $to';
  }

  @override
  String closePeriodDates(String from, String to) {
    return '$from إلى $to';
  }

  @override
  String get closeMonthlyReport => 'التقرير الشهري';

  @override
  String get closeReport => 'التقرير';

  @override
  String get closePeriod => 'الفترة';

  @override
  String closeFirstMonthlyReport(String date) {
    return 'يتوفر أول تقرير شهري ابتداءً من $date.';
  }

  @override
  String closeDayMonth(int day, String month) {
    return '$day $month';
  }

  @override
  String get closeNoReceiptsInPeriod => 'لا توجد فواتير في هذه الفترة.';

  @override
  String get closeRangeHint => 'اضغط على الشهر الأول ثم على الأخير.';

  @override
  String closeMonthAvailableHint(String month, String date) {
    return 'يتوفر $month ابتداءً من $date بعد انتهاء الشهر.';
  }

  @override
  String get closeTestMode => 'وضع التجربة';

  @override
  String get closePeriodPrinted => 'تمت طباعة التقرير.';

  @override
  String get closeSignatureYear => 'فاتورة التوقيع السنوية';

  @override
  String get closeSignatureMonth => 'فاتورة التوقيع الشهرية';

  @override
  String get closeSignatureComes => 'تصدر تلقائيًا مع الفاتورة التالية.';

  @override
  String closeSignatureCreated(String date, String time, int number) {
    return 'أُنشئت في $date الساعة $time، رقم الفاتورة $number';
  }

  @override
  String get closePrint => 'طباعة';

  @override
  String get closeDays => 'الأيام';

  @override
  String get closeMonths => 'الأشهر';

  @override
  String get closeScreenOnly => 'على الشاشة فقط، لا على الورق';

  @override
  String get closeAlsoOnPaper => 'تظهر أيضًا على الورق';

  @override
  String get closeOneMonth => 'شهر واحد';

  @override
  String get closeFromTo => 'من – إلى';

  @override
  String get closeYearBefore => 'السنة السابقة';

  @override
  String get closeYearAfter => 'السنة التالية';

  @override
  String get closeNoPrinter => 'لم يتم إعداد طابعة.';

  @override
  String get settingsTitle => 'الإعدادات';

  @override
  String settingsRegisterAt(String business) {
    return 'Kassa 1 في $business';
  }

  @override
  String get settingsDevices => 'الأجهزة في نقطة البيع هذه';

  @override
  String get settingsDrawer => 'درج النقود';

  @override
  String get settingsDrawerHelp => 'أوقفه إذا لم يكن هناك درج نقود.';

  @override
  String get settingsDeviceTest => 'اختبار الأجهزة';

  @override
  String get settingsDeviceTestHelp => 'طباعة تجريبية، فتح الدرج.';

  @override
  String get settingsDisplay => 'العرض';

  @override
  String get settingsImages => 'الأصناف مع الصور';

  @override
  String get settingsImagesHelp => 'أزرار كبيرة مع صورة.';

  @override
  String get settingsView => 'المظهر';

  @override
  String get settingsViewHelp =>
      'الوضع الداكن أريح في المساء وفي الأماكن المظلمة.';

  @override
  String get settingsThemeSystem => 'مثل الجهاز اللوحي';

  @override
  String get settingsThemeLight => 'فاتح';

  @override
  String get settingsThemeDark => 'داكن';

  @override
  String get settingsRegister => 'البيع';

  @override
  String get settingsVoidChef => 'الإلغاء للمدير فقط';

  @override
  String get settingsVoidChefHelp =>
      'لن يتمكن الموظفون عندها من إلغاء الفواتير.';

  @override
  String get settingsPayments => 'الدفع';

  @override
  String get settingsSplitPayment => 'جزء نقدًا والباقي بالبطاقة';

  @override
  String get settingsCardTip => 'إكرامية عند الدفع بالبطاقة';

  @override
  String get settingsDiscount => 'خصم';

  @override
  String get settingsOpenAmount => 'مبلغ حر';

  @override
  String get settingsAccessOff => 'إيقاف';

  @override
  String get settingsAccessAll => 'الجميع';

  @override
  String get settingsAccessChef => 'للمدير فقط';

  @override
  String get settingsKind => 'نوع الصندوق';

  @override
  String get settingsKindImbiss => 'وجبات سريعة';

  @override
  String get settingsKindImbissHelp => 'سجّل واقبض فورًا';

  @override
  String get settingsKindRestaurant => 'مطعم';

  @override
  String get settingsKindRestaurantHelp => 'الطاولات والطلبات المفتوحة';

  @override
  String settingsKindBlocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count طلب مفتوح. ادفعها أو ألغِها أولًا.',
      many: '$count طلبًا مفتوحًا. ادفعها أو ألغِها أولًا.',
      few: '$count طلبات مفتوحة. ادفعها أو ألغِها أولًا.',
      two: 'طلبان مفتوحان. ادفعهما أو ألغِهما أولًا.',
      one: 'طلب واحد مفتوح. ادفعه أو ألغِه أولًا.',
      zero: 'لا طلبات مفتوحة.',
    );
    return '$_temp0';
  }

  @override
  String get settingsKindPlanLocked => 'المطعم باقة منفصلة. اسأل مزوّد الخدمة.';

  @override
  String settingsKindPlanPending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'باقتك هي الوجبات السريعة. سيتحول الصندوق إلى الوجبات السريعة بعد دفع $count طلب مفتوح أو إلغائها.',
      many:
          'باقتك هي الوجبات السريعة. سيتحول الصندوق إلى الوجبات السريعة بعد دفع $count طلبًا مفتوحًا أو إلغائها.',
      few:
          'باقتك هي الوجبات السريعة. سيتحول الصندوق إلى الوجبات السريعة بعد دفع $count طلبات مفتوحة أو إلغائها.',
      two: 'باقتك هي الوجبات السريعة. سيتحول الصندوق إلى الوجبات السريعة بعد دفع الطلبين المفتوحين أو إلغائهما.',
      one: 'باقتك هي الوجبات السريعة. سيتحول الصندوق إلى الوجبات السريعة بعد دفع الطلب المفتوح أو إلغائه.',
      zero: 'باقتك هي الوجبات السريعة. سيتحول الصندوق إلى الوجبات السريعة.',
    );
    return '$_temp0';
  }

  @override
  String get settingsKindPlanRestaurant =>
      'باقتك هي المطعم. يمكنك ضبط صندوق واحد على الوجبات السريعة، مثلًا عند منضدة الاستلام.';

  @override
  String get settingsTables => 'الطاولات';

  @override
  String get settingsTableCount => 'عدد الطاولات';

  @override
  String get settingsOrderCancel => 'إلغاء المطلوب';

  @override
  String get settingsDepositReturn => 'إرجاع الرهن';

  @override
  String get settingsVoucher => 'قسيمة';

  @override
  String get settingsVoucherInfo => 'بيع القسائم واستخدامها';

  @override
  String get settingsInvoice => 'فاتورة لشركة';

  @override
  String get settingsInvoiceInfo => 'طباعة الفاتورة مع اسم العميل وعنوانه';

  @override
  String get settingsReceiptTitle => 'فاتورة العميل';

  @override
  String get settingsReceiptAlways => 'الطباعة دائمًا';

  @override
  String get settingsReceiptAlwaysInfo => 'بعد كل عملية بيع، كما كان من قبل';

  @override
  String get settingsReceiptBoth => 'طباعة ونسخة رقمية';

  @override
  String get settingsReceiptBothInfo => 'الطباعة مع عرض رمز QR أيضًا';

  @override
  String get settingsReceiptDigital => 'رقمي، والطباعة عند الطلب';

  @override
  String get settingsReceiptDigitalInfo => 'عرض رمز QR، والطباعة فقط عند النقر';

  @override
  String get settingsReceiptNeedsServer =>
      'يعمل فقط عندما يكون Kassa متصلًا بالخادم.';

  @override
  String get settingsReceiptQrHint =>
      'يجب أن يتمكن العميل من رؤية رمز QR على الشاشة.';

  @override
  String settingsVersion(String version) {
    return 'Kassa الإصدار $version';
  }

  @override
  String get kitchenTitle => 'المطبخ';

  @override
  String get kitchenVoided => 'إلغاء';

  @override
  String get kitchenCopy => 'نسخة';

  @override
  String get kitchenSample => 'تجربة';

  @override
  String kitchenTable(int number) {
    return 'طاولة $number';
  }

  @override
  String kitchenCounter(int number) {
    return 'الكاونتر $number';
  }

  @override
  String kitchenMovedTo(String from, String to) {
    return '$from أصبحت الآن $to';
  }

  @override
  String get settingsKitchen => 'المطبخ';

  @override
  String get settingsKitchenMode => 'تذكرة المطبخ';

  @override
  String get settingsKitchenOff => 'إيقاف';

  @override
  String get settingsKitchenAtReceiptPrinter => 'على طابعة الفواتير';

  @override
  String get settingsKitchenAtKitchenPrinter => 'على طابعة المطبخ';

  @override
  String get settingsKitchenLanguage => 'لغة تذكرة المطبخ';

  @override
  String get settingsKitchenNoPrinter =>
      'لم يتم إعداد طابعة المطبخ. لن تُطبع تذكرة المطبخ.';

  @override
  String get settingsKitchenCategories => 'الفئات الخاصة بالمطبخ';

  @override
  String get settingsKitchenCategoryOn => 'تظهر في تذكرة المطبخ';

  @override
  String get settingsKitchenCategoryOff => 'لا تظهر في تذكرة المطبخ';

  @override
  String get settingsKitchenPreview => 'معاينة';

  @override
  String get settingsKitchenSample => 'طباعة نموذج';

  @override
  String get settingsKitchenSamplePrinting => 'جارٍ الطباعة…';

  @override
  String get settingsKitchenSamplePrinted => 'تمت طباعة النموذج.';

  @override
  String get kassaKitchenNotPrinted => 'لم تُطبع تذكرة المطبخ';

  @override
  String get kassaKitchenPrint => 'طباعة تذكرة المطبخ';

  @override
  String get kassaKitchenPrinting => 'جارٍ طباعة تذكرة المطبخ…';

  @override
  String get kassaKitchenPrinted => 'تمت طباعة تذكرة المطبخ.';

  @override
  String get bonsKitchenNothing => 'لا يوجد في هذه الفاتورة شيء للمطبخ.';

  @override
  String get settingsKitchenNoReceiptPrinter =>
      'لم يتم إعداد طابعة الفواتير. لن تُطبع تذكرة المطبخ.';

  @override
  String kassaKitchenLateMore(int count) {
    return 'تذاكر مطبخ أخرى لم تُطبع: $count';
  }

  @override
  String get kassaKitchenDismiss => 'إخفاء';

  @override
  String get tipGuestPays => 'يدفع الضيف';

  @override
  String get tipTip => 'إكرامية';

  @override
  String get tipNone => 'بدون إكرامية';

  @override
  String tipToTerminal(String amount) {
    return 'إلى الجهاز $amount';
  }

  @override
  String tipConfirm(String amount) {
    return 'إكرامية $amount؟';
  }

  @override
  String get tipConfirmYes => 'نعم، صحيح';

  @override
  String get tipConfirmNo => 'تغيير';

  @override
  String get tipTooLow => 'المبلغ أقل من الإجمالي.';

  @override
  String kassaTipDone(String amount) {
    return 'منها إكرامية $amount';
  }

  @override
  String unclearTip(String amount) {
    return 'منها إكرامية $amount';
  }

  @override
  String get closeReasonTip => 'إكرامية';

  @override
  String get splitWhole => 'المبلغ كاملًا';

  @override
  String get splitPart => 'جزء نقدًا';

  @override
  String get splitCashPart => 'الجزء النقدي';

  @override
  String get splitRest => 'الباقي بالبطاقة';

  @override
  String splitGo(String amount) {
    return 'متابعة إلى البطاقة $amount';
  }

  @override
  String get splitNeedCash => 'أدخل الجزء النقدي.';

  @override
  String splitRestTooSmall(String amount) {
    return 'الباقي بالبطاقة $amount على الأقل.';
  }

  @override
  String splitCardFailed(String amount) {
    return 'لم يتم الدفع بالبطاقة. أعد $amount نقدًا أو حاول مرة أخرى.';
  }

  @override
  String kassaCashPartDone(String amount) {
    return 'الجزء النقدي $amount';
  }

  @override
  String unclearCashPart(String amount) {
    return 'تم استلام الجزء النقدي $amount بالفعل.';
  }

  @override
  String unclearReturnCash(String amount) {
    return 'أعد $amount نقدًا.';
  }

  @override
  String bonsVoidMixedCash(String amount) {
    return 'أعد $amount نقدًا.';
  }

  @override
  String bonsVoidCardBack(String amount) {
    return 'استرد $amount في SumUp.';
  }

  @override
  String bonsVoidCardBackTip(String amount, String tip) {
    return 'استرد $amount في SumUp، منها إكرامية $tip.';
  }

  @override
  String bonsVoidCashIn(String amount) {
    return 'تستردّ $amount نقدًا.';
  }

  @override
  String bonsVoidVoucherBack(String code, String amount) {
    return 'تستعيد القسيمة $code مبلغ $amount.';
  }

  @override
  String bonsVoidVoucherSold(String code) {
    return 'لن تكون القسيمة $code صالحة بعد ذلك. يرجى استرجاع ورقة القسيمة.';
  }

  @override
  String get discountTitle => 'خصم';

  @override
  String discountOn(String what) {
    return 'خصم على: $what';
  }

  @override
  String get discountWholeReceipt => 'الفاتورة كاملة';

  @override
  String get discountReason => 'السبب';

  @override
  String get discountReasonRegular => 'زبون دائم';

  @override
  String get discountReasonStaff => 'موظف';

  @override
  String get discountReasonComplaint => 'شكوى';

  @override
  String get discountReasonPromotion => 'عرض';

  @override
  String get discountReasonInvitation => 'ضيافة';

  @override
  String get discountHeight => 'المقدار';

  @override
  String get discountAmount => 'مبلغ';

  @override
  String get discountNew => 'الجديد';

  @override
  String get discountRemove => 'إزالة';

  @override
  String get discountApply => 'تطبيق';

  @override
  String get discountLineHint => 'لخصم سطر واحد، المس السطر في الفاتورة.';

  @override
  String discountRowPercent(int percent, String reason) {
    return 'خصم $percent % $reason';
  }

  @override
  String discountRowAmount(String reason) {
    return 'خصم $reason';
  }

  @override
  String get openAmountTitle => 'مبلغ حر';

  @override
  String get openAmountAmount => 'المبلغ';

  @override
  String get openAmountTax => 'نسبة الضريبة';

  @override
  String get openAmountAdd => 'أضف إلى الفاتورة';

  @override
  String get openAmountNeedTax => 'اختر نسبة الضريبة';

  @override
  String openAmountLine(int percent) {
    return 'متفرقات $percent %';
  }

  @override
  String get closeDiscounts => 'الخصومات';

  @override
  String get closeCardTip => 'إكرامية البطاقة';

  @override
  String get closeCardAccount => 'إلى حساب البطاقة';

  @override
  String get bonsSubtotal => 'المجموع الفرعي';

  @override
  String get bonsTipIncluded => 'منها إكرامية';

  @override
  String get kassaMore => 'المزيد';

  @override
  String get kassaDepositReturn => 'إرجاع الرهن';

  @override
  String get depositReturnTotal => 'المُرجَع';

  @override
  String get depositReturnAdd => 'أضف إلى الفاتورة';

  @override
  String kassaPayOut(String amount) {
    return 'صرف نقدًا $amount';
  }

  @override
  String get kassaDepositReturnDenied => 'إرجاع الرهن غير مسموح لك.';

  @override
  String get kassaPayOutDone => 'ادفع للزبون';

  @override
  String get kassaVoucher => 'قسيمة';

  @override
  String get voucherSell => 'بيع';

  @override
  String get voucherCheck => 'تحقّق';

  @override
  String get voucherOther => 'مبلغ آخر';

  @override
  String get voucherAdd => 'أضف إلى الفاتورة';

  @override
  String voucherRange(String min, String max) {
    return 'من $min إلى $max';
  }

  @override
  String get voucherNotWithRedeem => 'تُدفع هذه الفاتورة بقسيمة.';

  @override
  String get voucherCode => 'الرمز';

  @override
  String get voucherValue => 'القيمة';

  @override
  String get voucherBalance => 'الرصيد';

  @override
  String get voucherUnknown => 'هذه القسيمة غير معروفة في الصندوق.';

  @override
  String get voucherReadFailed => 'لم ينجح ذلك. يرجى المحاولة مرة أخرى.';

  @override
  String get voucherStateActive => 'صالحة';

  @override
  String get voucherStateEmpty => 'مستنفدة';

  @override
  String get voucherStateVoided => 'ملغاة';

  @override
  String get voucherStateOverdrawn => 'رصيد سالب';

  @override
  String get voucherIsTest => 'قسيمة تجريبية';

  @override
  String get voucherMoveSale => 'بيعت';

  @override
  String get voucherMoveRedeem => 'استُخدمت';

  @override
  String get voucherMoveVoidSale => 'أُلغي البيع';

  @override
  String get voucherMoveVoidRedeem => 'أُلغي الاستخدام';

  @override
  String get voucherMoveOther => 'قيد آخر';

  @override
  String get voucherPrint => 'اطبع القسيمة';

  @override
  String get bonsVoidVoucherRedeemed =>
      'تم استخدام القسيمة بالفعل. لا يمكن إلغاء هذه الفاتورة.';

  @override
  String get bonsVoucherPrinted => 'تمت طباعة القسيمة';

  @override
  String get kassaPayVoucher => 'قسيمة';

  @override
  String get voucherRedeemTitle => 'استخدام قسيمة';

  @override
  String get voucherDue => 'المطلوب دفعه';

  @override
  String get voucherUse => 'سيُستخدم';

  @override
  String get voucherLeft => 'المتبقي في القسيمة';

  @override
  String voucherRedeemAll(String amount) {
    return 'استخدم $amount';
  }

  @override
  String voucherRedeemPart(String amount, String rest) {
    return 'استخدم $amount، والباقي $rest';
  }

  @override
  String get voucherEmpty => 'هذه القسيمة مستنفدة.';

  @override
  String get voucherVoided => 'هذه القسيمة ملغاة.';

  @override
  String get voucherTestOnly => 'هذه قسيمة تجريبية.';

  @override
  String get voucherLiveOnly => 'هذه القسيمة غير صالحة في الوضع التجريبي.';

  @override
  String get voucherAlreadyOnReceipt =>
      'هذه القسيمة موجودة بالفعل في الفاتورة.';

  @override
  String get kassaDue => 'المتبقي للدفع';

  @override
  String get kassaFinishVoucher => 'إتمام بالقسيمة';

  @override
  String get kassaPaidByVoucher => 'دُفع بقسيمة';

  @override
  String get voucherChanged => 'تغيّر الرصيد. يُرجى المراجعة مرة أخرى.';

  @override
  String unclearVoucherPart(String amount) {
    return 'بالقسيمة $amount';
  }

  @override
  String voucherWithCode(String code) {
    return 'قسيمة $code';
  }

  @override
  String get invoiceButton => 'فاتورة لشركة';

  @override
  String get invoiceRecipient => 'الفاتورة إلى';

  @override
  String get invoicePrint => 'اطبع فاتورة الشركة';

  @override
  String get invoiceChange => 'تغيير';

  @override
  String get invoicePrinted => 'طُبعت فاتورة الشركة.';

  @override
  String get invoiceHint400 =>
      'أكثر من 400 €: تحتاج الفاتورة إلى اسم العميل وعنوانه.';

  @override
  String get customerPickerTitle => 'اختر عميل شركة';

  @override
  String get customerAll => 'الكل';

  @override
  String get customerNew => 'عميل جديد';

  @override
  String get customerEmpty => 'لا يوجد عميل شركة محفوظ بعد.';

  @override
  String get customerFormTitle => 'مستلم الفاتورة';

  @override
  String get customerName => 'اسم الشركة';

  @override
  String get customerAddress1 => 'الشارع ورقم المبنى';

  @override
  String get customerAddress2 => 'الرمز البريدي والمدينة';

  @override
  String get customerVatId => 'الرقم الضريبي (إن وُجد)';

  @override
  String get customerKeep => 'احفظ كعميل شركة';

  @override
  String get customerSave => 'اعتماد';

  @override
  String get customerCancel => 'إلغاء';

  @override
  String get customerSaveFailed => 'لم ينجح ذلك. يرجى المحاولة مرة أخرى.';

  @override
  String get customerNameMissing => 'يُرجى إدخال الاسم.';

  @override
  String get customerAddressMissing => 'يُرجى إدخال العنوان.';

  @override
  String get customerVatIdMissing =>
      'فوق 10.000 € تحتاج الفاتورة إلى الرقم الضريبي للعميل.';

  @override
  String get customerTooLong => 'النص طويل جدًا.';

  @override
  String get kassaReceiptQrCaption => 'خذ الفاتورة على هاتفك';

  @override
  String get kassaPrintReceiptNow => 'اطبع الفاتورة';

  @override
  String get kassaReceiptOfflinePrinted =>
      'لا يوجد إنترنت، تتم طباعة الفاتورة.';

  @override
  String get kassaReceiptOfflineLater =>
      'لا يوجد إنترنت: الفاتورة الرقمية متاحة لاحقًا.';

  @override
  String get bonsDeliveryTitle => 'الفاتورة';

  @override
  String get bonsDeliveryPrinted => 'تمت الطباعة';

  @override
  String get bonsDeliveryDigital => 'عُرضت رقميًا';

  @override
  String get closeVoucherPaid => 'مدفوع بقسيمة';

  @override
  String get closeVoucherSold => 'قسائم مباعة';

  @override
  String get closeDepositReturn => 'إرجاع الرهن';

  @override
  String get closeTaxVouchers => 'منها قسائم';

  @override
  String get bonsPaymentVoucher => 'قسيمة';

  @override
  String get bonsFilterVoucher => 'قسيمة';

  @override
  String get bonsCashPaidOut => 'دُفع نقدًا';

  @override
  String get bonsVoucherLeft => 'الرصيد المتبقي';

  @override
  String get tablesInstantSale => 'بيع فوري';

  @override
  String get tablesNewCounterOrder => 'طلب جديد على الكاونتر';

  @override
  String tablesTable(int number) {
    return 'طاولة $number';
  }

  @override
  String tablesCounter(int number) {
    return 'الكاونتر $number';
  }

  @override
  String tablesSince(String time) {
    return 'منذ $time';
  }

  @override
  String get tablesNotOrdered => 'لم يُرسل الطلب';

  @override
  String get tablesKitchenMissing => 'تذكرة المطبخ لم تُطبع';

  @override
  String tablesHandheldReceiptMissing(int number, String name) {
    return 'الإيصال $number لـ$name من الجهاز المحمول لم يُطبع.';
  }

  @override
  String tablesHandheldReceiptMissingPlain(int number) {
    return 'الإيصال $number من الجهاز المحمول لم يُطبع.';
  }

  @override
  String get tablesInterim => 'فاتورة مؤقتة';

  @override
  String get tablesCardPending => 'الدفع بالبطاقة معلّق';

  @override
  String get tablesBackToTables => 'الطاولات';

  @override
  String get closeOrders => 'الطلبات';

  @override
  String get closeOpenOrders => 'طلبات مفتوحة';

  @override
  String closeOpenOrdersHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'يبقى $count طلب مفتوحًا وستظهر غدًا من جديد.',
      many: 'يبقى $count طلبًا مفتوحًا وستظهر غدًا من جديد.',
      few: 'تبقى $count طلبات مفتوحة وستظهر غدًا من جديد.',
      two: 'يبقى طلبان مفتوحين وسيظهران غدًا من جديد.',
      one: 'يبقى طلب واحد مفتوحًا وسيظهر غدًا من جديد.',
      zero: 'لا تبقى طلبات مفتوحة.',
    );
    return '$_temp0';
  }

  @override
  String get closeCancelledBefore => 'أُلغي قبل الفاتورة';

  @override
  String get orderOrdered => 'تم الطلب';

  @override
  String get orderNew => 'جديد';

  @override
  String orderRound(int round, String time) {
    return 'الجولة $round، $time';
  }

  @override
  String get orderPlace => 'إرسال الطلب';

  @override
  String get orderPay => 'دفع';

  @override
  String orderLinePaid(int count) {
    return 'مدفوع: $count';
  }

  @override
  String get orderNewEmpty => 'لا جديد بعد';

  @override
  String get orderClearNew => 'مسح';

  @override
  String get orderNewCleared => 'أُزيلت الأسطر الجديدة';

  @override
  String orderKitchenMissing(String name) {
    return 'لم تُطبع تذكرة مطبخ لـ $name. يرجى التحقق في المطبخ.';
  }

  @override
  String get orderKitchenPrint => 'طباعة';

  @override
  String get orderRoundReprint => 'تذكرة المطبخ مرة أخرى';

  @override
  String get orderReasonWrongEntry => 'أُدخل بالخطأ';

  @override
  String get orderReasonGuestDeclined => 'الضيف لم يعد يريده';

  @override
  String get orderReasonSoldOut => 'نفد';

  @override
  String get orderReasonComplaint => 'شكوى';

  @override
  String get orderReasonNotPaid => 'لم يُدفع';

  @override
  String get orderCancelTitle => 'إلغاء';

  @override
  String orderCancelOpenCount(int count) {
    return 'المفتوح: $count';
  }

  @override
  String get orderCancelQuantity => 'الكمية';

  @override
  String get orderCancelReason => 'السبب';

  @override
  String get orderCancelConfirm => 'إلغاء';

  @override
  String get orderCancelAllOpen => 'إلغاء كل المفتوح';

  @override
  String orderCancelAllQuestion(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'إلغاء كل القطع المفتوحة ($count)؟',
      two: 'إلغاء القطعتين المفتوحتين؟',
      one: 'إلغاء القطعة المفتوحة؟',
    );
    return '$_temp0 لا يمكن التراجع عن ذلك.';
  }

  @override
  String orderCancelAllNew(int count, String lines) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'يسقط معها $count من الأسطر تحت «جديد»: $lines.',
      two: 'يسقط معها سطران تحت «جديد»: $lines.',
      one: 'يسقط معها سطر واحد تحت «جديد»: $lines.',
    );
    return '$_temp0';
  }

  @override
  String get orderCancelAllConfirm => 'إلغاء الكل';

  @override
  String get orderCancelBack => 'رجوع';

  @override
  String get orderCancelChefOnly => 'المدير فقط يمكنه إلغاء المطلوب.';

  @override
  String get orderPayAll => 'الكل';

  @override
  String get orderPayAllHint => 'كل المفتوح في فاتورة واحدة';

  @override
  String get orderPaySplit => 'منفصل';

  @override
  String get orderPaySplitHint => 'قطعة قطعة على عدة فواتير';

  @override
  String get orderSplitTitle => 'دفع منفصل';

  @override
  String get orderSplitTable => 'على الطاولة';

  @override
  String get orderSplitBill => 'هذه الفاتورة';

  @override
  String get orderSplitTakeAll => 'الكل';

  @override
  String get orderSplitContinue => 'التالي';

  @override
  String get orderSplitBack => 'رجوع';

  @override
  String get orderSplitTableEmpty => 'كل شيء على هذه الفاتورة.';

  @override
  String get orderSplitBillEmpty => 'اضغط على قطعة على الطاولة لنقلها إلى هنا.';

  @override
  String orderSplitRow(
    int quantity,
    String details,
    String amount,
    String column,
    String target,
  ) {
    return '$quantity × $details، $amount يورو، $column، اللمس ينقل إلى $target';
  }

  @override
  String get orderPayBack => 'رجوع';

  @override
  String get orderPayNextBill => 'الفاتورة التالية';

  @override
  String get orderPayDone => 'تم';

  @override
  String get orderPayChanged => 'تغيّر هذا الطلب. يُرجى الاختيار من جديد.';

  @override
  String unclearOrderUnreadable(String name) {
    return 'لم يعد بالإمكان إنشاء الفاتورة. اختر «لا»: يبقى $name مفتوحًا ويمكن تحصيله من جديد. إذا وصل المبلغ إلى SumUp، فأعِده أولًا من تطبيق SumUp.';
  }

  @override
  String unclearOrderEffectPaidPrint(String name) {
    return 'يسجّل Kassa الفاتورة كدفع بالبطاقة ويطبعها. تصبح أصناف $name عندها مدفوعة.';
  }

  @override
  String unclearOrderEffectPaid(String name) {
    return 'يسجّل Kassa الفاتورة كدفع بالبطاقة. تصبح أصناف $name عندها مدفوعة.';
  }

  @override
  String unclearOrderEffectOpen(String name) {
    return 'يتجاهل Kassa الدفع. يبقى $name مفتوحًا ويمكن تحصيله من جديد؛ تبقى الفاتورة الحالية كما هي.';
  }

  @override
  String get orderInterim => 'فاتورة مؤقتة';

  @override
  String get orderMoveTable => 'تغيير الطاولة';

  @override
  String get orderOrderFirst => 'أرسل الطلب أولاً.';

  @override
  String get orderNothingOpen => 'لا شيء مفتوح.';

  @override
  String get orderInterimPrinting => 'جارٍ طباعة الفاتورة المؤقتة …';

  @override
  String get orderInterimPrinted => 'تمت طباعة الفاتورة المؤقتة.';

  @override
  String get orderInterimNotRecorded =>
      'تمت طباعة الفاتورة المؤقتة، لكنها لم تُسجَّل في السجل.';

  @override
  String get orderInterimFailed =>
      'لم تنجح طباعة الفاتورة المؤقتة. حاول مرة أخرى.';

  @override
  String get orderMoveNoFreeTable => 'لا توجد طاولة فارغة.';

  @override
  String get bonsTabReceipts => 'الفواتير';

  @override
  String get bonsTabOrders => 'الطلبات';

  @override
  String get bonsOrderOpen => 'مفتوح';

  @override
  String get bonsOrderPaid => 'مدفوع';

  @override
  String get bonsOrderCancelled => 'ملغى';

  @override
  String get bonsOrdersNone => 'لا توجد طلبات اليوم بعد.';

  @override
  String get bonsOrderNothingSelected => 'اضغط على طلب لعرض سجله.';

  @override
  String get bonsLogOpened => 'تم الفتح';

  @override
  String bonsLogRound(int round, String lines) {
    return 'الجولة $round: $lines';
  }

  @override
  String bonsLogCancelled(String lines, String reason) {
    return 'أُلغي: $lines، $reason';
  }

  @override
  String bonsLogInterim(String amount) {
    return 'فاتورة مؤقتة $amount';
  }

  @override
  String bonsLogMoved(String from, String to) {
    return '$from أصبحت الآن $to';
  }

  @override
  String bonsLogPaid(int number, String amount) {
    return 'دُفع بالفاتورة $number: $amount';
  }

  @override
  String bonsLogPaymentVoided(int number) {
    return 'أُلغيت الفاتورة $number';
  }

  @override
  String get bonsLogReopened => 'أُعيد فتحه';

  @override
  String get bonsLogClosed => 'انتهى';

  @override
  String get bonsLogOther => 'إدخال آخر';

  @override
  String get bonsLogBack => 'العودة إلى السجل';

  @override
  String bonsVoidReopensAt(String name) {
    return 'ستعود البنود بعد ذلك مفتوحة على $name.';
  }

  @override
  String get bonsVoidReopensCounter =>
      'ستعود البنود بعد ذلك مفتوحة كطلب على الكاونتر.';

  @override
  String get kitchenStationBar => 'البار';

  @override
  String get kitchenStationSchank => 'ركن المشروبات';

  @override
  String get kitchenStationGrill => 'الشواية';

  @override
  String get kitchenStationPizza => 'البيتزا';

  @override
  String get kitchenStationSushi => 'السوشي';

  @override
  String get kitchenStationCold => 'المطبخ البارد';

  @override
  String get kitchenStationDessert => 'الحلويات';

  @override
  String get kitchenStationKitchen2 => 'المطبخ 2';

  @override
  String kitchenCourseHold(int number) {
    return 'الطبق $number: انتظار';
  }

  @override
  String get kitchenCall => 'ابدأ';

  @override
  String kitchenCourse(int number) {
    return 'الطبق $number';
  }

  @override
  String get stationKitchen => 'المطبخ';

  @override
  String get stationBar => 'البار';

  @override
  String get stationSchank => 'ركن المشروبات';

  @override
  String get stationGrill => 'الشواية';

  @override
  String get stationPizza => 'البيتزا';

  @override
  String get stationSushi => 'السوشي';

  @override
  String get stationCold => 'المطبخ البارد';

  @override
  String get stationDessert => 'الحلويات';

  @override
  String get stationKitchen2 => 'المطبخ 2';

  @override
  String stationSlipMissing(String station) {
    return 'تذكرة المطبخ لم تُطبع: $station';
  }

  @override
  String stationNotPrinted(String stations) {
    return 'لم تُطبع تذكرة المطبخ: $stations';
  }

  @override
  String stationSlipMissingHint(String name, String station) {
    return 'لم تُطبع تذكرة مطبخ لـ $name. يرجى التحقق في محطة $station.';
  }

  @override
  String get stationAdd => 'محطة أخرى';

  @override
  String get stationSheetTitle => 'محطة';

  @override
  String get stationPrints => 'تطبع';

  @override
  String get stationOwnPrinter => 'طابعة خاصة';

  @override
  String get stationNoPrinter =>
      'لم يتم إعداد طابعة. لن تُطبع تذكرة مطبخ من هذه المحطة.';

  @override
  String get stationRemove => 'إزالة المحطة';

  @override
  String stationRemoveQuestion(String name) {
    return 'هل تريد إزالة المحطة $name؟ ستعود فئاتها إلى المطبخ. ستُخفى تذاكر المطبخ الخاصة بهذه المحطة التي لم تُطبع بعد.';
  }

  @override
  String get stationRemoveConfirm => 'إزالة';

  @override
  String get stationRemoveBack => 'رجوع';

  @override
  String stationRemoveBlocked(int count) {
    return 'هذا ممكن فقط عندما لا يبقى أي طلب مفتوح. المفتوح: $count.';
  }

  @override
  String get stationNone => 'بدون ورقة';

  @override
  String get stationCategories => 'المحطة لكل فئة';

  @override
  String get courseSetting => 'الأطباق';

  @override
  String get courseSettingHelp =>
      'اطلب المقبلات والطبق الرئيسي معًا. ينتظر المطبخ حتى تبدأ الطبق.';

  @override
  String courseBlocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'في $count طلب طبق ينتظر. ابدأها أولًا.',
      many: 'في $count طلبًا طبق ينتظر. ابدأها أولًا.',
      few: 'في $count طلبات طبق ينتظر. ابدأها أولًا.',
      two: 'في طلبين طبق ينتظر. ابدأهما أولًا.',
      one: 'في طلب واحد طبق ينتظر. ابدأه أولًا.',
      zero: 'لا توجد طلبات فيها طبق ينتظر.',
    );
    return '$_temp0';
  }

  @override
  String get courseNext => 'الطبق التالي';

  @override
  String courseNumber(int n) {
    return 'الطبق $n';
  }

  @override
  String courseWaitingMark(int n) {
    return 'ينتظر · الطبق $n';
  }

  @override
  String get courseRemove => 'إزالة الفاصل';

  @override
  String courseCall(int n) {
    return 'ابدأ الطبق $n';
  }

  @override
  String courseWaiting(int n) {
    return 'الطبق $n ينتظر';
  }

  @override
  String courseCalledLog(int n) {
    return 'تم بدء الطبق $n';
  }

  @override
  String get courseCallFailed => 'لم يتم حفظ بدء الطبق. حاول مرة أخرى.';

  @override
  String get soldOutToday => 'نفد اليوم';

  @override
  String get soldOutBack => 'متوفر من جديد';

  @override
  String get soldOutLabel => 'نفد';

  @override
  String get soldOutLockToday => 'إيقاف البيع لهذا اليوم';

  @override
  String soldOutCloseHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count صنف نفد اليوم ويعود غدًا.',
      many: '$count صنفًا نفدت اليوم وتعود غدًا.',
      few: '$count أصناف نفدت اليوم وتعود غدًا.',
      two: 'صنفان نفدا اليوم ويعودان غدًا.',
      one: 'صنف واحد نفد اليوم ويعود غدًا.',
      zero: 'لا توجد أصناف نافدة اليوم.',
    );
    return '$_temp0';
  }

  @override
  String get soldOutLockFailed => 'تم الإلغاء. لم يتم إيقاف بيع الصنف.';

  @override
  String openOrdersNotice(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count طلب مفتوح',
      many: '$count طلبًا مفتوحًا',
      few: '$count طلبات مفتوحة',
      two: 'طلبان مفتوحان',
      one: 'طلب واحد مفتوح',
      zero: 'لا طلبات مفتوحة',
    );
    return '$_temp0';
  }

  @override
  String get openOrdersOpen => 'فتح';

  @override
  String get openOrdersBack => 'العودة إلى البيع';

  @override
  String orderDoneToast(String name) {
    return 'تم إنهاء $name.';
  }

  @override
  String get roomSectionTitle => 'الأقسام';

  @override
  String get roomEmptyHint => 'عدة أقسام؟ أضف القسم الأول.';

  @override
  String get roomAdd => 'إضافة قسم';

  @override
  String get roomSheetTitle => 'قسم';

  @override
  String get roomFirstTable => 'أول طاولة';

  @override
  String get roomCount => 'العدد';

  @override
  String roomRange(int first, int last) {
    return 'الطاولات $first إلى $last';
  }

  @override
  String roomRangeOne(int number) {
    return 'الطاولة $number';
  }

  @override
  String get roomRemove => 'إزالة القسم';

  @override
  String roomRemoveQuestion(String name) {
    return 'هل تريد إزالة القسم $name؟';
  }

  @override
  String get roomRemoveConfirm => 'إزالة';

  @override
  String get roomRemoveBack => 'رجوع';

  @override
  String roomRemoveBlocked(int count) {
    return 'هذا ممكن فقط عندما لا يبقى أي طلب مفتوح في هذا القسم. المفتوح: $count.';
  }

  @override
  String get roomTablesHint => 'الطاولات تُضبط في الأقسام.';

  @override
  String get roomNameLokal => 'الصالة';

  @override
  String get roomNameGastgarten => 'الحديقة';

  @override
  String get roomNameTerrasse => 'التراس';

  @override
  String get roomNameBar => 'البار';

  @override
  String get roomNameSaal => 'القاعة';

  @override
  String get roomNameStueberl => 'الغرفة الصغيرة';

  @override
  String get roomNameWintergarten => 'الحديقة الشتوية';

  @override
  String get roomNameOben => 'الطابق العلوي';

  @override
  String get roomNameKeller => 'القبو';

  @override
  String get roomNameNebenraum => 'الغرفة الجانبية';

  @override
  String roomTabBusy(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count طاولة مشغولة',
      many: '$count طاولة مشغولة',
      few: '$count طاولات مشغولة',
      two: 'طاولتان مشغولتان',
      one: 'طاولة واحدة مشغولة',
      zero: 'لا طاولات مشغولة',
    );
    return '$name، $_temp0';
  }

  @override
  String get planArrange => 'ترتيب';

  @override
  String get planArrangeDone => 'تم';

  @override
  String get planArrangeHint => 'اضغط على طاولة، ثم اضغط على مكانها.';

  @override
  String get planNoSpace => 'لا يوجد مكان هنا.';

  @override
  String get planShapeSquare => 'مربع';

  @override
  String get planShapeRound => 'دائري';

  @override
  String get planShapeWide => 'عرضي';

  @override
  String get planShapeTall => 'طولي';

  @override
  String get planTakeOut => 'إزالة من المخطط';

  @override
  String get planSelected => 'محدد';

  @override
  String planCell(int column, int row) {
    return 'العمود $column، الصف $row';
  }

  @override
  String get allergenRowLabel => 'مسببات الحساسية';

  @override
  String get allergenNotRecorded => 'غير مسجّلة';

  @override
  String get allergenNone => 'لا يوجد';

  @override
  String get allergenSave => 'حفظ';

  @override
  String get allergenSaveNone => 'حفظ: بدون مسببات حساسية';

  @override
  String get allergenReset => 'إعادة إلى غير مسجّلة';

  @override
  String get allergenResetQuestion =>
      'حذف مسببات الحساسية المسجّلة؟ سيعود الصنف إلى «غير مسجّلة».';

  @override
  String get allergenResetBack => 'رجوع';

  @override
  String get allergenResetConfirm => 'حذف';

  @override
  String get allergenBack => 'رجوع';

  @override
  String get allergenNameA => 'حبوب تحتوي على الغلوتين';

  @override
  String get allergenNameB => 'القشريات';

  @override
  String get allergenNameC => 'البيض';

  @override
  String get allergenNameD => 'السمك';

  @override
  String get allergenNameE => 'الفول السوداني';

  @override
  String get allergenNameF => 'الصويا';

  @override
  String get allergenNameG => 'الحليب أو اللاكتوز';

  @override
  String get allergenNameH => 'المكسرات';

  @override
  String get allergenNameL => 'الكرفس';

  @override
  String get allergenNameM => 'الخردل';

  @override
  String get allergenNameN => 'السمسم';

  @override
  String get allergenNameO => 'الكبريتيت';

  @override
  String get allergenNameP => 'الترمس';

  @override
  String get allergenNameR => 'الرخويات';

  @override
  String get allergenPrint => 'طباعة قائمة مسببات الحساسية';

  @override
  String get allergenPrinted => 'تمت طباعة قائمة مسببات الحساسية.';

  @override
  String get allergenSoldOutNone =>
      'لا يوجد أي من مسببات الحساسية الـ14 الرئيسية (بحسب قائمة الطعام)';

  @override
  String get allergenSoldOutUnknown => 'مسببات الحساسية غير مسجّلة';

  @override
  String get stationPrinterSearch => 'البحث عن طابعة';

  @override
  String get handOverTable => 'تسليم الطاولة';

  @override
  String get handOverCounter => 'تسليم الطلب';

  @override
  String get handOverLocked => 'دفع البطاقة مفتوح.';

  @override
  String get handOverChef => 'صلاحيات المدير';

  @override
  String handOverDone(String name, String to) {
    return '$name أصبحت الآن مع $to.';
  }

  @override
  String get handOverFailed => 'لم ينجح ذلك. يرجى المراجعة مرة أخرى.';

  @override
  String orderLogHandedOver(String from, String to) {
    return 'تم التسليم من $from إلى $to';
  }

  @override
  String get staffCardTitle => 'الموظفون';

  @override
  String get staffCardAccess => 'من يمكنه فتح طاولة مشغولة؟';

  @override
  String get staffCardAccessOwn => 'المسؤول فقط';

  @override
  String get staffCardLogout => 'تسجيل الخروج بعد كل طلب';

  @override
  String get staffCardLogoutHelp =>
      'بعد الطلب وبعد تحصيل الدفع، يطلب الصندوق رمز PIN مرة أخرى.';

  @override
  String get staffCardTipPayout => 'يُدفع بقشيش البطاقة نقدًا';

  @override
  String get staffCardTipPayoutHelp =>
      'عندها تخصمه التسوية من «النقد الواجب تسليمه».';

  @override
  String tablesNotYours(String name, String owner) {
    return '$name من مسؤولية $owner.';
  }

  @override
  String get tablesFilterAll => 'الكل';

  @override
  String get tablesFilterMine => 'طاولاتي';

  @override
  String get settlementTitle => 'التسوية';

  @override
  String get settlementMine => 'حسابي';

  @override
  String get settlementTotal => 'المجموع';

  @override
  String get settlementCardTip => 'بقشيش البطاقة';

  @override
  String get settlementOpen => 'ما زال مفتوحًا';

  @override
  String settlementOpenTables(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count طاولة',
      many: '$count طاولة',
      few: '$count طاولات',
      two: 'طاولتان',
      one: 'طاولة واحدة',
      zero: 'لا طاولات',
    );
    return '$_temp0';
  }

  @override
  String get settlementHandOverAll => 'تسليم الكل';

  @override
  String get settlementPrinted => 'تمت طباعة التسوية.';

  @override
  String get settlementCashDue => 'النقد الواجب تسليمه';

  @override
  String settlementTipOwed(String amount) {
    return 'ما زال لك $amount من البقشيش.';
  }

  @override
  String settlementTipOwedFor(String name, String amount) {
    return 'ما زال لـ$name مبلغ $amount من البقشيش.';
  }

  @override
  String get settlementStaffToday => 'الموظفون اليوم';

  @override
  String handOverAllDone(int count, String to) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'أصبحت $count طاولة الآن مع $to.',
      many: 'أصبحت $count طاولة الآن مع $to.',
      few: 'أصبحت $count طاولات الآن مع $to.',
      two: 'أصبحت طاولتان الآن مع $to.',
      one: 'أصبحت طاولة واحدة الآن مع $to.',
    );
    return '$_temp0';
  }

  @override
  String handOverAllSkipped(int n) {
    return '$n لم تُسلَّم: دفع البطاقة مفتوح.';
  }

  @override
  String get setupHandheld => 'الاتصال كجهاز محمول';

  @override
  String get setupHandheldHint => 'باستخدام الرمز من الكاشير';

  @override
  String get handheldScanHint =>
      'امسح الرمز على الكاشير: الإعدادات، الأجهزة المحمولة، ربط جهاز محمول.';

  @override
  String get handheldBack => 'رجوع';

  @override
  String get handheldConnecting => 'جارٍ الاتصال …';

  @override
  String handheldPaired(String name, int number) {
    return 'تم الاتصال بـ $name. هذا الجهاز هو الجهاز المحمول $number.';
  }

  @override
  String get handheldUnreachable =>
      'لا يمكن الوصول إلى الكاشير عبر شبكة Wi-Fi هذه.';

  @override
  String get handheldCodeExpired =>
      'لم يعد هذا الرمز صالحًا. اعرض رمزًا جديدًا على الكاشير.';

  @override
  String handheldNeedsVersion(String version) {
    return 'يحتاج هذا الجهاز المحمول إلى الإصدار $version.';
  }

  @override
  String get handheldCameraDenied => 'لا يُسمح لتطبيق Kassa باستخدام الكاميرا.';

  @override
  String get handheldCameraRetry => 'حاول مرة أخرى';

  @override
  String get handheldScanAgain => 'امسح مرة أخرى';

  @override
  String handheldNumber(int number) {
    return 'الجهاز المحمول $number';
  }

  @override
  String linkOnline(String name) {
    return 'متصل بـ $name';
  }

  @override
  String get linkConnecting => 'جارٍ الاتصال …';

  @override
  String get linkOffline => 'لا يوجد اتصال بالكاشير';

  @override
  String get handheldCardTitle => 'الأجهزة المحمولة';

  @override
  String get handheldCardHelp =>
      'يأخذ النُّدُل الطلبات عند الطاولة بالهاتف. يجب أن يبقى الكاشير قيد التشغيل.';

  @override
  String get handheldCardPair => 'ربط جهاز محمول';

  @override
  String get handheldCardConnected => 'متصل';

  @override
  String handheldCardLastSeen(String time) {
    return 'آخر ظهور الساعة $time';
  }

  @override
  String get handheldCardNeverSeen => 'غير متصل';

  @override
  String get handheldCardListenError =>
      'لا يستطيع الكاشير الاستماع في شبكة Wi-Fi. الأجهزة المحمولة لا تتصل حاليًا.';

  @override
  String get handheldCardRemove => 'إزالة';

  @override
  String handheldCardRemoved(int number) {
    return 'تمت إزالة الجهاز المحمول $number.';
  }

  @override
  String handheldCardNowConnected(int number) {
    return 'الجهاز المحمول $number متصل الآن.';
  }

  @override
  String get handheldPairHint =>
      'على الجهاز المحمول افتح Kassa، واضغط على «الاتصال كجهاز محمول» ثم امسح هذا الرمز.';

  @override
  String get handheldPairValid => 'الرمز صالح لمدة خمس دقائق ولجهاز واحد فقط.';

  @override
  String get handheldPairClose => 'إغلاق';

  @override
  String get handheldPairNoWifi => 'الكاشير غير متصل بأي شبكة Wi-Fi.';

  @override
  String get handheldPairExpired => 'انتهت صلاحية الرمز.';

  @override
  String get handheldPairNewCode => 'رمز جديد';

  @override
  String get handheldPairFailed => 'تعذّر إنشاء الرمز.';

  @override
  String get handheldPairQr => 'رمز QR لربط جهاز محمول';

  @override
  String handheldPinPaused(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'رموز PIN خاطئة كثيرة. تبقّت $n ثانية.',
      many: 'رموز PIN خاطئة كثيرة. تبقّت $n ثانية.',
      few: 'رموز PIN خاطئة كثيرة. تبقّت $n ثوانٍ.',
      two: 'رموز PIN خاطئة كثيرة. تبقّت ثانيتان.',
      one: 'رموز PIN خاطئة كثيرة. تبقّت ثانية واحدة.',
      zero: 'رموز PIN خاطئة كثيرة. تبقّى $n ثانية.',
    );
    return '$_temp0';
  }

  @override
  String get handheldLogout => 'تسجيل الخروج';

  @override
  String get handheldCounterNew => 'طلب عند الكاونتر';

  @override
  String handheldSlipMissing(String name) {
    return 'تذكرة المطبخ لم تُطبع: $name';
  }

  @override
  String handheldNewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count صنف تحت جديد',
      many: '$count صنفًا تحت جديد',
      few: '$count أصناف تحت جديد',
      two: 'صنفان تحت جديد',
      one: 'صنف واحد تحت جديد',
      zero: 'لا شيء تحت جديد',
    );
    return '$_temp0';
  }

  @override
  String get handheldTabMenu => 'القائمة';

  @override
  String handheldTabOrdered(int count) {
    return 'تم الطلب ($count)';
  }

  @override
  String get handheldSending => 'جارٍ الإرسال …';

  @override
  String handheldPlaced(String name) {
    return '$name: تم الطلب.';
  }

  @override
  String get handheldRefusedMenuChanged =>
      'تغيّرت القائمة. يرجى المراجعة وإرسال الطلب مرة أخرى.';

  @override
  String handheldRefusedSoldOut(String names) {
    return 'نفد: $names.';
  }

  @override
  String handheldRefusedNotOnMenu(String names) {
    return 'لم يعد في القائمة: $names.';
  }

  @override
  String handheldRefusedLocked(String name) {
    return 'يجري دفع بالبطاقة عند $name.';
  }

  @override
  String get handheldRefusedChanged => 'تغيّرت الطاولة.';

  @override
  String get handheldRefusedFailed =>
      'لم يتمكن الكاشير من الحفظ. يرجى المحاولة مرة أخرى.';

  @override
  String get handheldRefusedNotAllowed => 'هذا غير مسموح.';

  @override
  String get handheldRefusedNoPrinter =>
      'لا توجد طابعة إيصالات معدّة في الكاشير.';

  @override
  String get handheldRefusedNothing => 'لا شيء تحت جديد.';

  @override
  String handheldLineRemoved(String name) {
    return 'تمت إزالة $name.';
  }

  @override
  String handheldRefusedTableTaken(String name) {
    return '$name مشغولة.';
  }

  @override
  String get handheldNoAnswer =>
      'لا رد من الكاشير. الحالة المعروضة هي المعتمدة.';

  @override
  String handheldInterimSent(String name) {
    return 'تُطبع الفاتورة المؤقتة لـ$name عند الكاشير.';
  }

  @override
  String handheldInterimFailed(String name) {
    return 'لم تُطبع الفاتورة المؤقتة لـ$name.';
  }

  @override
  String get handheldOrderedEmpty => 'لم يُطلب شيء بعد.';

  @override
  String handheldStaleAt(String time) {
    return 'الحالة حتى $time';
  }

  @override
  String get handheldPlaceWaiting => 'لم يصل إلى المطبخ بعد. بانتظار الكاشير …';

  @override
  String get handheldInDoubt =>
      'سيتبيّن ما إذا كان الطلب قد وصل فور رد الكاشير.';

  @override
  String handheldNotPlacedYet(String name) {
    return '$name لم يُطلب بعد. يرجى النقر على «إرسال الطلب» مرة أخرى.';
  }

  @override
  String handheldCheckIfPlaced(String name) {
    return 'يرجى التحقق لدى الكاشير مما إذا كان $name قد طُلب.';
  }

  @override
  String get handheldNotFound =>
      'لم يُعثر على الكاشير. هل الكاشير يعمل وعلى نفس شبكة Wi-Fi؟';

  @override
  String get handheldSearchAgain => 'البحث مرة أخرى';

  @override
  String get handheldRescan => 'المسح من جديد';

  @override
  String get handheldRemoved =>
      'لم يعد هذا الجهاز المحمول مسجّلًا لدى الكاشير.';

  @override
  String get handheldTryAgain => 'حاول مرة أخرى';

  @override
  String get handheldSignInAgain => 'يرجى تسجيل الدخول من جديد.';

  @override
  String get handheldRefusedCounting =>
      'الكاشير يقوم الآن بإغلاق اليوم. يرجى الانتظار قليلاً.';

  @override
  String get handheldPayAtRegister => 'الرجاء التحصيل عند الكاشير.';

  @override
  String get handheldPayTooLittle => 'المبلغ المدفوع أقل من المستحق.';

  @override
  String get handheldPayOpen => 'المتبقي';

  @override
  String handheldSplitCount(int chosen, int open) {
    return '$chosen من $open';
  }

  @override
  String handheldSplitSum(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count قطعة',
      many: '$count قطعة',
      few: '$count قطع',
      two: 'قطعتان',
      one: 'قطعة واحدة',
      zero: 'لا قطع',
    );
    return 'هذه الفاتورة: $_temp0';
  }

  @override
  String get handheldSplitLess => 'إرجاع قطعة واحدة';

  @override
  String get handheldPayBooking => 'جارٍ التسجيل …';

  @override
  String get handheldPayWaiting => 'بانتظار الكاشير …';

  @override
  String get handheldCardAtRegister => 'البطاقة عند الكاشير من فضلك.';

  @override
  String get handheldPaidPrinting => 'تتم طباعة الإيصال عند الكاشير.';

  @override
  String get handheldPaidOfflinePrinting =>
      'لا يوجد إنترنت. تتم طباعة الإيصال عند الكاشير.';

  @override
  String get handheldPaidPrintAtRegister => 'الرجاء طباعة الإيصال عند الكاشير.';

  @override
  String get handheldPayNotStored =>
      'تعذّر على الجهاز المحمول حفظ الدفع. الرجاء التحصيل عند الكاشير.';

  @override
  String get handheldPaidScan => 'يمسح الضيف الرمز.';

  @override
  String handheldPaidTitle(String name, int number) {
    return '$name · الإيصال $number';
  }

  @override
  String handheldPaidDone(String name) {
    return '$name: تم الدفع.';
  }

  @override
  String get handheldPayInDoubt =>
      'سيتبيّن ما إذا كانت الدفعة قد سُجّلت فور رد الكاشير.';

  @override
  String handheldPayLineSent(String name) {
    return '$name: سيتبيّن ما إذا كانت الدفعة قد سُجّلت فور رد الكاشير.';
  }

  @override
  String handheldPayLinePaid(String name, String change) {
    return '$name: تم الدفع. الباقي $change';
  }

  @override
  String handheldPayLineNotPaid(String name) {
    return '$name لم يُدفع بعد. يرجى النقر على «إتمام» مرة أخرى.';
  }

  @override
  String handheldPayLineCheck(String name) {
    return 'يرجى التحقق لدى الكاشير مما إذا كان $name قد دُفع.';
  }

  @override
  String get handheldPayLineShow => 'عرض الإيصال';

  @override
  String get handheldPayLineOk => 'حسنًا';

  @override
  String handheldPayLineMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+ $count سطر آخر',
      many: '+ $count سطرًا آخر',
      few: '+ $count أسطر أخرى',
      two: '+ سطران آخران',
      one: '+ سطر آخر',
      zero: '+ $count أسطر أخرى',
    );
    return '$_temp0';
  }

  @override
  String get handheldSettlementReload => 'إعادة التحميل';

  @override
  String get handheldSettlementNoAnswer => 'لا رد من الكاشير.';

  @override
  String get handheldSettlementPrinting => 'تتم طباعة التسوية عند الكاشير.';

  @override
  String settingsVersionImbiss(String version) {
    return 'Kassa Imbiss الإصدار $version';
  }

  @override
  String settingsVersionGastro(String version) {
    return 'Kassa Gastro الإصدار $version';
  }

  @override
  String get stockTitle => 'المخزون';

  @override
  String get stockViewStock => 'المتوفر';

  @override
  String get stockViewShopping => 'إعادة الشراء';

  @override
  String stockViewShoppingCount(int count) {
    return 'إعادة الشراء ($count)';
  }

  @override
  String get stockViewRecipes => 'الوصفات';

  @override
  String get stockNew => 'صنف مخزون جديد';

  @override
  String get stockNewTitle => 'اسم الصنف';

  @override
  String get stockNext => 'التالي';

  @override
  String get stockUnitTitle => 'الوحدة';

  @override
  String get stockUnitQuestion => 'كيف يُعدّ هذا الصنف؟';

  @override
  String get stockUnitPiece => 'قطعة';

  @override
  String get stockUnitPieceHelp => 'خبز، علب، زجاجات';

  @override
  String get stockUnitKg => 'كيلوغرام';

  @override
  String get stockUnitKgHelp => 'لحم، سلطة، أرز (الوصفة بالغرام)';

  @override
  String get stockUnitLiter => 'لتر';

  @override
  String get stockUnitLiterHelp => 'صلصة، زيت (الوصفة بالمليلتر)';

  @override
  String get stockSymbolPiece => 'قطعة';

  @override
  String get stockEmptyTitle => 'لا توجد أصناف مخزون بعد';

  @override
  String get stockEmptyBody =>
      'أضف المكونات والمشروبات. كل عملية بيع تخصمها بعد ذلك حسب الوصفة.';

  @override
  String get stockStatusEmpty => 'نفد';

  @override
  String get stockStatusLow => 'منخفض';

  @override
  String get stockDelivery => 'توريد';

  @override
  String get stockCounted => 'تم العدّ';

  @override
  String get stockWaste => 'تالف';

  @override
  String get stockEntryDelivery => 'كم وصل؟';

  @override
  String get stockEntryCount => 'كم يوجد؟';

  @override
  String get stockEntryWaste => 'كم تَلِف؟';

  @override
  String stockCountHelp(String amount) {
    return 'حتى الآن: $amount';
  }

  @override
  String get stockMin => 'الحد الأدنى';

  @override
  String get stockMinHelp =>
      'إذا نزل المخزون تحت هذا الحد، يظهر الصنف في قائمة الشراء.';

  @override
  String get stockTarget => 'التعبئة حتى';

  @override
  String get stockTargetHelp =>
      'الكمية المطلوبة بعد الشراء. إذا تُركت فارغة: ضعف الحد الأدنى.';

  @override
  String get stockPack => 'حجم العبوة';

  @override
  String get stockPackHelp =>
      'الكمية في صندوق أو عبوة واحدة. تُقرّب قائمة الشراء إلى عبوات كاملة.';

  @override
  String get stockNotSet => 'غير محدد';

  @override
  String get stockUnitLocked => 'لا يمكن تغيير الوحدة بعد أول قيد.';

  @override
  String get stockUsedIn => 'مستخدم في';

  @override
  String get stockUsedNowhere => 'ليس في أي وصفة بعد.';

  @override
  String get stockRemove => 'إزالة الصنف';

  @override
  String stockRemoved(String name) {
    return 'تمت إزالة $name.';
  }

  @override
  String get stockRename => 'تغيير الاسم';

  @override
  String stockDeliveredToast(String name, String amount) {
    return '$name: تم توريد $amount.';
  }

  @override
  String stockCountedToast(String name, String amount) {
    return '$name: تم عدّ $amount.';
  }

  @override
  String stockWasteToast(String name, String amount) {
    return '$name: تلف $amount.';
  }

  @override
  String get stockShoppingEmpty => 'كل شيء متوفر.';

  @override
  String get stockShoppingEmptyBody => 'لا شيء تحت الحد الأدنى.';

  @override
  String stockShoppingStock(String amount) {
    return 'المتوفر $amount';
  }

  @override
  String stockShoppingBuy(String amount) {
    return 'اشترِ: $amount';
  }

  @override
  String get stockShoppingNoAmount => 'حدّد الكمية';

  @override
  String get stockDelivered => 'تم التوريد';

  @override
  String get stockPrint => 'طباعة قائمة الشراء';

  @override
  String get stockPrinted => 'تمت طباعة قائمة الشراء.';

  @override
  String get stockRecipeOptions => 'الخيارات';

  @override
  String get stockRecipeNone => 'لا وصفة';

  @override
  String get stockRecipeNothing => 'لا شيء هنا';

  @override
  String get stockRecipeNothingBody => 'أضف الأصناف في قسم الأصناف.';

  @override
  String get stockCountSelf => 'يُعدّ بنفسه';

  @override
  String get stockCountSelfHelp => 'للمشروبات: كل قطعة مبيعة تخصم قطعة واحدة.';

  @override
  String stockCountSelfCategory(int count) {
    return 'الفئة كلها تُعدّ بنفسها ($count)';
  }

  @override
  String stockCountSelfDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تمت إضافة $count صنف.',
      many: 'تمت إضافة $count صنفًا.',
      few: 'تمت إضافة $count أصناف.',
      two: 'تمت إضافة صنفين.',
      one: 'تمت إضافة صنف واحد.',
      zero: 'لم تتم إضافة أي صنف.',
    );
    return '$_temp0';
  }

  @override
  String get stockRecipeItemHint => 'يُخصم مع كل عملية بيع.';

  @override
  String get stockRecipeOptionHint => 'يُخصم عند اختيار هذا الخيار.';

  @override
  String get stockAddIngredient => 'إضافة مكوّن';

  @override
  String get stockPickTitle => 'أي صنف؟';

  @override
  String get stockPickEmpty => 'كل الأصناف موجودة في الوصفة بالفعل.';

  @override
  String stockEntryRecipe(String name) {
    return 'الكمية لكل حصة من $name';
  }

  @override
  String stockIngredientRemove(String name) {
    return 'إزالة $name';
  }

  @override
  String stockIngredientRemoved(String name) {
    return 'تمت إزالة $name من الوصفة.';
  }
}
