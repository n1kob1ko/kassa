// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'l10n.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class L10nTr extends L10n {
  L10nTr([String locale = 'tr']) : super(locale);

  @override
  String get languageSectionTitle => 'Dil';

  @override
  String get languageSheetTitle => 'Dil';

  @override
  String get languageChangeLabel => 'Dili değiştir';

  @override
  String get loginTitle => 'PIN girin';

  @override
  String get loginHint => 'Herkesin kendi PIN\'i var';

  @override
  String get loginWrongPin => 'Bu PIN kayıtlı değil.';

  @override
  String get loginFailed => 'Olmadı. Lütfen tekrar deneyin.';

  @override
  String loginDigitsEntered(int filled) {
    return '4 haneden $filled tanesi girildi';
  }

  @override
  String get shellTabKassa => 'Kasa';

  @override
  String get shellTabBons => 'Fişler';

  @override
  String get shellTabOverview => 'Genel bakış';

  @override
  String get shellTabItems => 'Ürünler';

  @override
  String get shellTabClose => 'Kapanış';

  @override
  String get shellOffline => 'İnternet yok. Nakit satış devam ediyor.';

  @override
  String shellSwitchStaff(String name) {
    return 'Personel değiştir, giriş yapan: $name';
  }

  @override
  String get shellSettings => 'Ayarlar';

  @override
  String get uiUndo => 'Geri al';

  @override
  String get uiKeypadComma => 'Virgül';

  @override
  String get uiKeypadDot => 'Nokta';

  @override
  String get uiKeypadDelete => 'Son haneyi sil';

  @override
  String get uiReceiptQr => 'Fiş QR kodu';

  @override
  String get uiListSeparator => ', ';

  @override
  String kassaItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ürün',
    );
    return '$_temp0';
  }

  @override
  String kassaCategoryLabel(String name, String items) {
    return '$name, $items';
  }

  @override
  String get kassaFavorites => 'Favoriler';

  @override
  String get kassaWithImages => 'Resimli';

  @override
  String get kassaCompact => 'Kompakt';

  @override
  String get kassaPlusDeposit => '+ depozito';

  @override
  String get kassaNotForSale => 'Satışta değil';

  @override
  String kassaOnReceipt(int count) {
    return 'Fişte $count adet';
  }

  @override
  String get kassaTagVegan => 'VEGAN';

  @override
  String get kassaTagSpicy => 'ACI';

  @override
  String kassaOneLess(String name) {
    return 'Bir azalt: $name';
  }

  @override
  String kassaOneMore(String name) {
    return 'Bir artır: $name';
  }

  @override
  String get kassaReceipt => 'Fiş';

  @override
  String get kassaClearCart => 'Fişi temizle';

  @override
  String get kassaCartCleared => 'Fiş temizlendi';

  @override
  String get kassaEmptyTitle => 'Henüz ürün yok';

  @override
  String get kassaEmptyHint =>
      'Bir ürüne dokunun. Her dokunuş fişe bir adet ekler.';

  @override
  String get kassaTotal => 'Toplam';

  @override
  String kassaDepositIncluded(String amount) {
    return 'Depozito dahil $amount';
  }

  @override
  String kassaTaxIncluded(String amount) {
    return 'KDV dahil $amount';
  }

  @override
  String get kassaCash => 'Nakit';

  @override
  String get kassaCard => 'Kart';

  @override
  String get kassaCardNotSetUp => 'kurulmadı';

  @override
  String get kassaCardLoggedOut => 'oturum kapalı';

  @override
  String get kassaCardNoInternet => 'internet yok';

  @override
  String kassaCardFrom(String amount) {
    return 'en az $amount';
  }

  @override
  String get kassaCancel => 'Vazgeç';

  @override
  String get kassaAddToReceipt => 'Fişe ekle';

  @override
  String kassaStillToChoose(String groups) {
    return 'Seçilecek: $groups';
  }

  @override
  String get kassaPickOne => 'bir seçim';

  @override
  String get kassaAtMostOne => 'en fazla bir';

  @override
  String kassaAtLeast(int min) {
    return 'en az $min';
  }

  @override
  String kassaUpTo(int max) {
    return 'en fazla $max';
  }

  @override
  String get kassaPleaseChoose => 'Lütfen seçin';

  @override
  String kassaChosenCount(int count) {
    return '$count seçildi';
  }

  @override
  String kassaOptionChosen(String name) {
    return '$name, seçildi';
  }

  @override
  String get kassaPayCashTitle => 'Nakit ödeme';

  @override
  String get kassaBackToReceipt => 'Fişe dön';

  @override
  String get kassaAmountDue => 'Ödenecek';

  @override
  String get kassaGiven => 'Alınan';

  @override
  String get kassaExact => 'Tam';

  @override
  String get kassaOtherAmount => 'Başka tutar';

  @override
  String get kassaShowSuggestions => 'Önerileri göster';

  @override
  String get kassaStillMissing => 'Eksik';

  @override
  String get kassaChange => 'Para üstü';

  @override
  String get kassaSaveFailed => 'Fiş kaydedilemedi. Lütfen tekrar deneyin.';

  @override
  String get kassaFinish => 'Tamamla';

  @override
  String get kassaFinishAndPrint => 'Tamamla ve fiş yazdır';

  @override
  String get kassaWaitingForCard => 'Kart bekleniyor';

  @override
  String get kassaCardHint =>
      'Müşteri kartını veya telefonunu cihaza yaklaştırır.';

  @override
  String get kassaPaid => 'Ödendi';

  @override
  String kassaReceiptNumber(int number) {
    return 'Fiş No. $number';
  }

  @override
  String get kassaPaidExact => 'Tam ödendi';

  @override
  String get kassaGiveChange => 'Para üstünü verin';

  @override
  String get kassaGiveChangeFromDrawer => 'Para üstünü çekmeceden verin';

  @override
  String get kassaPaidByCard => 'Kartla ödendi';

  @override
  String get kassaNextCustomer => 'Sonraki müşteri';

  @override
  String get kassaPrinting => 'Fiş yazdırılıyor…';

  @override
  String get kassaPrinted => 'Fiş yazdırıldı';

  @override
  String get kassaPrintAgain => 'Tekrar yazdır';

  @override
  String get cardAlreadyRunning => 'Zaten bir kart ödemesi sürüyor.';

  @override
  String get cardEmptyReceipt => 'Fiş boş.';

  @override
  String cardMinimum(String amount) {
    return 'Kartla ödeme en az $amount.';
  }

  @override
  String get cardNotStarted => 'Kart ödemesi başlatılamadı.';

  @override
  String get cardDeclined => 'Kart ödemesi tamamlanmadı.';

  @override
  String get cardCancelled => 'Kart ödemesi iptal edildi.';

  @override
  String get cardNoInternet => 'İnternet yok. Kartla ödeme şu an yapılamıyor.';

  @override
  String get cardNotLoggedIn =>
      'SumUp\'ta oturum açılmamış. Lütfen Ayarlar\'dan oturum açın.';

  @override
  String get cardNoReader =>
      'Kart okuyucu bağlı değil. Lütfen Ayarlar\'dan bağlayın.';

  @override
  String get cardPermission => 'Kassa\'nın Bluetooth ve konum izni gerekiyor.';

  @override
  String get cardFailed => 'Kart ödemesi başarısız oldu.';

  @override
  String cardFailedDetail(String detail) {
    return 'Kart ödemesi başarısız oldu. ($detail)';
  }

  @override
  String get printNotSetUp => 'Fiş yazıcısı kurulmamış.';

  @override
  String get printUnreachable => 'Yazıcı hazır değil. Açık ve bağlı mı?';

  @override
  String get printNoPermission =>
      'Kassa yazıcıyı kullanamıyor. Lütfen izin verin.';

  @override
  String get printPaperOut => 'Yazıcı hazır değil. Kağıt bitti.';

  @override
  String get printCoverOpen => 'Yazıcı hazır değil. Kapak açık.';

  @override
  String get printTimeout => 'Yazıcı hazır değil. Yanıt vermiyor.';

  @override
  String outageTitle(String since) {
    return 'İmza $since itibarıyla devre dışı';
  }

  @override
  String get outageSellOn => 'Satışa normal şekilde devam edebilirsiniz.';

  @override
  String get outageKeepsWorking =>
      'Kassa çalışmaya devam ediyor. Lütfen yöneticiye haber verin.';

  @override
  String get outageRejected =>
      'A-Trust giriş bilgilerini reddetti. Lütfen yöneticiyi çağırın.';

  @override
  String get outageNotYet => 'Henüz çalışmıyor.';

  @override
  String get outageBack => 'İmza yeniden çalışıyor.';

  @override
  String get outageRetry => 'Tekrar kontrol et';

  @override
  String get outageRepin => 'PIN\'i yeniden gir';

  @override
  String get unclearTitle => 'Bu kart ödemesi başarılı oldu mu?';

  @override
  String unclearStarted(String time, String name) {
    return '$name tarafından $time saatinde başlatıldı';
  }

  @override
  String unclearMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 've $count tane daha',
    );
    return '$_temp0';
  }

  @override
  String unclearNoAnswer(String amount, String time) {
    return 'Kassa SumUp\'tan yanıt alamadı. SumUp uygulamasında Satışlar bölümünde $time saatindeki $amount tutarının gelip gelmediğine bakın.';
  }

  @override
  String get unclearUnreadable =>
      'Menü değiştiği için fiş artık oluşturulamıyor. Hayır\'ı seçin. Para SumUp\'a ulaştıysa SumUp uygulamasında iade edin ve yeniden tahsil edin.';

  @override
  String get unclearFailed => 'Olmadı. Lütfen tekrar deneyin.';

  @override
  String get unclearYes => 'Evet, ulaştı';

  @override
  String get unclearNo => 'Hayır, ulaşmadı';

  @override
  String get unclearEffectPaidPrint =>
      'Kassa fişi kartla ödeme olarak kaydeder ve yazdırır.';

  @override
  String get unclearEffectPaid => 'Kassa fişi kartla ödeme olarak kaydeder.';

  @override
  String get unclearEffectRestore =>
      'Kassa ödemeyi siler ve ürünleri yeniden fişe ekler.';

  @override
  String get unclearEffectDiscard =>
      'Kassa ödemeyi siler. Mevcut fiş olduğu gibi kalır.';

  @override
  String get unclearConfirm => 'Onayla';

  @override
  String get unclearBack => 'Geri';

  @override
  String get dateMonthJanuary => 'Ocak';

  @override
  String get dateMonthFebruary => 'Şubat';

  @override
  String get dateMonthMarch => 'Mart';

  @override
  String get dateMonthApril => 'Nisan';

  @override
  String get dateMonthMay => 'Mayıs';

  @override
  String get dateMonthJune => 'Haziran';

  @override
  String get dateMonthJuly => 'Temmuz';

  @override
  String get dateMonthAugust => 'Ağustos';

  @override
  String get dateMonthSeptember => 'Eylül';

  @override
  String get dateMonthOctober => 'Ekim';

  @override
  String get dateMonthNovember => 'Kasım';

  @override
  String get dateMonthDecember => 'Aralık';

  @override
  String get dateWeekdayMonday => 'Pazartesi';

  @override
  String get dateWeekdayTuesday => 'Salı';

  @override
  String get dateWeekdayWednesday => 'Çarşamba';

  @override
  String get dateWeekdayThursday => 'Perşembe';

  @override
  String get dateWeekdayFriday => 'Cuma';

  @override
  String get dateWeekdaySaturday => 'Cumartesi';

  @override
  String get dateWeekdaySunday => 'Pazar';

  @override
  String get dateWeekdayShortMonday => 'Pzt';

  @override
  String get dateWeekdayShortTuesday => 'Sal';

  @override
  String get dateWeekdayShortWednesday => 'Çar';

  @override
  String get dateWeekdayShortThursday => 'Per';

  @override
  String get dateWeekdayShortFriday => 'Cum';

  @override
  String get dateWeekdayShortSaturday => 'Cmt';

  @override
  String get dateWeekdayShortSunday => 'Paz';

  @override
  String dateWeekdayDayMonth(String weekday, int day, String month) {
    return '$day $month $weekday';
  }

  @override
  String get bonsTitle => 'Fişler';

  @override
  String bonsToday(String day) {
    return 'Bugün, $day';
  }

  @override
  String bonsDayLabel(String weekday, int day, String month) {
    return '$day $month $weekday';
  }

  @override
  String get bonsChooseDay => 'Gün seçin';

  @override
  String get bonsNoneThatDay => 'Bu günde fiş yok.';

  @override
  String get bonsNoneToday => 'Bugün henüz fiş yok.';

  @override
  String get bonsNoneForFilter => 'Bu filtreye uygun fiş yok.';

  @override
  String get bonsFilterAll => 'Tümü';

  @override
  String get bonsCash => 'Nakit';

  @override
  String get bonsCard => 'Kart';

  @override
  String get bonsCashAndCard => 'Nakit + kart';

  @override
  String get bonsVoided => 'İptal edildi';

  @override
  String get bonsVoidReceipt => 'İptal fişi';

  @override
  String get bonsKindStart => 'Başlangıç fişi';

  @override
  String get bonsKindMonth => 'Aylık fiş';

  @override
  String get bonsKindYear => 'Yıllık fiş';

  @override
  String get bonsKindZero => 'Sıfır fiş';

  @override
  String get bonsKindCollective => 'Toplu fiş';

  @override
  String get bonsKindClosing => 'Kapanış fişi';

  @override
  String bonsNumberShort(int number) {
    return 'No. $number';
  }

  @override
  String get bonsPrint => 'Yazdır';

  @override
  String get bonsVoid => 'İptal et';

  @override
  String get bonsNothingSelected => 'Görmek için bir fişe dokunun.';

  @override
  String bonsTime(String time) {
    return '$time';
  }

  @override
  String get bonsDeposit => 'Depozito';

  @override
  String bonsTaxRate(int percent) {
    return 'KDV $percent %';
  }

  @override
  String get bonsPayment => 'Ödeme';

  @override
  String bonsVoidOf(String number) {
    return 'Fiş No. $number iptali';
  }

  @override
  String bonsVoidedBy(String name) {
    return 'İptal eden: $name';
  }

  @override
  String bonsCreatedBy(String name) {
    return 'Oluşturan: $name';
  }

  @override
  String bonsRungUpBy(String name) {
    return 'Kasiyer: $name';
  }

  @override
  String get bonsVoidedNotCounted =>
      'İptal edildi. Bu fiş ciroya dahil edilmez.';

  @override
  String bonsVoidedByNotCounted(String name) {
    return '$name tarafından iptal edildi. Bu fiş ciroya dahil edilmez.';
  }

  @override
  String bonsCashBoxId(String id) {
    return 'Kasa kimliği $id';
  }

  @override
  String get bonsTestReceipt => 'Test fişi';

  @override
  String get bonsDeviceFailed => 'Güvenlik cihazı arızalı';

  @override
  String get bonsOutageTitle => 'Güvenlik cihazı arızası';

  @override
  String bonsOutageStart(String number, String time) {
    return 'Başlangıç: Fiş No. $number, $time';
  }

  @override
  String bonsOutageEnd(String number, String time) {
    return 'Bitiş: Fiş No. $number, $time';
  }

  @override
  String bonsOutageCount(String count) {
    return 'İmzasız fişler: $count';
  }

  @override
  String get bonsProbeSignature => 'Deneme imzalı test fişi.';

  @override
  String get bonsQrOnPaper => 'QR kod basılı fişte de bulunur.';

  @override
  String get bonsVoidFailed => 'İptal kaydedilemedi. Lütfen tekrar deneyin.';

  @override
  String get bonsVoidOlderThanProbe =>
      'Bu fiş deneme imzasından eski ve iptal edilemez.';

  @override
  String get bonsVoidFromTestTime =>
      'Bu fiş test döneminden ve iptal edilemez.';

  @override
  String bonsVoidQuestion(int number) {
    return 'Fiş No. $number iptal edilsin mi?';
  }

  @override
  String bonsVoidCashBack(String amount) {
    return '$amount nakit iade edersiniz.';
  }

  @override
  String get bonsVoidCardHint =>
      'Para otomatik olarak iade edilmez. Lütfen ödemeyi SumUp uygulamasında iade edin.';

  @override
  String get bonsVoidConfirmCard => 'İptal et, iadeyi SumUp\'ta yapacağım';

  @override
  String get bonsVoidConfirm => 'Evet, iptal et';

  @override
  String get itemsTitle => 'Ürünler';

  @override
  String get itemsWithChoice => 'Seçenekli';

  @override
  String itemsPlusDeposit(String amount) {
    return 'artı $amount depozito';
  }

  @override
  String get itemsColumnItem => 'Ürün';

  @override
  String get itemsPrice => 'Fiyat';

  @override
  String get itemsFavorite => 'Favori';

  @override
  String get itemsInSale => 'Satışta';

  @override
  String itemsFavoriteRemove(String name) {
    return '$name favorilerden çıkar';
  }

  @override
  String itemsFavoriteAdd(String name) {
    return '$name favorilere ekle';
  }

  @override
  String itemsInSaleLabel(String name) {
    return '$name satışta';
  }

  @override
  String get itemsChangePrice => 'Fiyatı değiştir';

  @override
  String itemsDepositToggle(String amount) {
    return 'Depozito $amount';
  }

  @override
  String get itemsVegan => 'Vegan';

  @override
  String get itemsSpicy => 'Acı';

  @override
  String get itemsTaxRate => 'KDV oranı';

  @override
  String get itemsChoiceWhenRinging => 'Fişe eklerken seçenekler';

  @override
  String itemsChoiceGroups(String groups) {
    return '$groups.';
  }

  @override
  String get itemsWriteFailed => 'Olmadı. Lütfen tekrar deneyin.';

  @override
  String itemsNewPrice(String amount) {
    return 'Yeni fiyat, şu an $amount';
  }

  @override
  String get itemsApply => 'Uygula';

  @override
  String get itemsNewItem => 'Yeni ürün';

  @override
  String get itemsNewCategory => 'Kategori';

  @override
  String get itemsEditCategory => 'Kategoriyi düzenle';

  @override
  String get itemsName => 'Ad';

  @override
  String get itemsSave => 'Kaydet';

  @override
  String get itemsCreate => 'Ekle';

  @override
  String get itemsNext => 'İleri';

  @override
  String get itemsChangeName => 'Adı değiştir';

  @override
  String get itemsCategory => 'Kategori';

  @override
  String get itemsRemove => 'Ürünü kaldır';

  @override
  String itemsRemoved(String name) {
    return '$name kaldırıldı';
  }

  @override
  String itemsRemovedList(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Kaldırılan ürünler ($count)',
      one: 'Kaldırılan ürün (1)',
    );
    return '$_temp0';
  }

  @override
  String get itemsRestore => 'Geri al';

  @override
  String get itemsMoveTitle => 'Hangi kategoriye?';

  @override
  String get categorySheetNewTitle => 'Yeni kategori';

  @override
  String get categorySheetEditTitle => 'Kategoriyi düzenle';

  @override
  String get categoryTicketTo => 'Fiş nereye gider';

  @override
  String get categoryTicketToHint =>
      'Bu kasa için geçerlidir. Ayarlar’da Mutfak bölümünden de değiştirilebilir.';

  @override
  String get categoryRemove => 'Kategoriyi kaldır';

  @override
  String categoryRemoveBlocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'İçinde hâlâ $count ürün var. Kategori boş olunca kaldırılabilir.',
      one: 'İçinde hâlâ 1 ürün var. Kategori boş olunca kaldırılabilir.',
    );
    return '$_temp0';
  }

  @override
  String categoryRemoved(String name) {
    return '$name kaldırıldı';
  }

  @override
  String get overviewTitle => 'Genel bakış';

  @override
  String get overviewRangeToday => 'Bugün';

  @override
  String get overviewRange7 => '7 gün';

  @override
  String get overviewRange30 => '30 gün';

  @override
  String get overviewLast7 => 'Son 7 gün';

  @override
  String get overviewLast30 => 'Son 30 gün';

  @override
  String overviewHourRange(int from, int to) {
    return '$from:00–$to:00';
  }

  @override
  String overviewSameAsWeekday(String weekday) {
    return 'Geçen $weekday ile aynı';
  }

  @override
  String overviewMoreThanWeekday(int percent, String weekday) {
    return 'Geçen $weekday gününden $percent % fazla';
  }

  @override
  String overviewLessThanWeekday(int percent, String weekday) {
    return 'Geçen $weekday gününden $percent % az';
  }

  @override
  String overviewSameAsDaysBefore(int days) {
    return 'Önceki $days gün ile aynı';
  }

  @override
  String overviewMoreThanDaysBefore(int percent, int days) {
    return 'Önceki $days günden $percent % fazla';
  }

  @override
  String overviewLessThanDaysBefore(int percent, int days) {
    return 'Önceki $days günden $percent % az';
  }

  @override
  String get overviewRevenue => 'Ciro';

  @override
  String get overviewReceipts => 'Fişler';

  @override
  String get overviewPerReceipt => 'Fiş başına';

  @override
  String get overviewVoids => 'İptaller';

  @override
  String get overviewPerHour => 'Saatlik ciro';

  @override
  String get overviewPerDay => 'Günlük ciro';

  @override
  String get overviewNoneInRange => 'Bu dönemde henüz fiş yok.';

  @override
  String overviewBarLabel(String label, String amount) {
    return '$label, $amount';
  }

  @override
  String get overviewLoadFailed => 'Rakamlar yüklenemedi.';

  @override
  String get overviewRetry => 'Tekrar dene';

  @override
  String get overviewPayments => 'Ödeme yöntemleri';

  @override
  String get overviewNoReceipts => 'Henüz fiş yok.';

  @override
  String get overviewTopItems => 'En çok satanlar';

  @override
  String get overviewByCategory => 'Kategoriye göre';

  @override
  String closeClockTime(String time) {
    return '$time';
  }

  @override
  String closeBonCount(int count, String formatted) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$formatted fiş',
    );
    return '$_temp0';
  }

  @override
  String get closeReasonBank => 'Banka';

  @override
  String get closeReasonPurchase => 'Alışveriş';

  @override
  String get closeReasonChange => 'Bozuk para';

  @override
  String get closeReasonOther => 'Diğer';

  @override
  String get closeCashIn => 'Para girişi';

  @override
  String get closeCashOut => 'Para çıkışı';

  @override
  String get closeCloseSheet => 'Kapat';

  @override
  String get closeAmount => 'Tutar';

  @override
  String get closeReason => 'Neden';

  @override
  String get closeSaveCashIn => 'Girişi kaydet';

  @override
  String get closeSaveCashOut => 'Çıkışı kaydet';

  @override
  String get closeFloatTitle => 'Bozuk para';

  @override
  String get closeFloatQuestionDrawer =>
      'Sabah çekmecede ne kadar bozuk para vardı?';

  @override
  String get closeFloatQuestion => 'Sabah ne kadar bozuk para vardı?';

  @override
  String get closeSaveFloat => 'Bozuk parayı kaydet';

  @override
  String get closeNothingTyped => 'Henüz bir şey girilmedi';

  @override
  String get closeExact => 'Tam tutuyor';

  @override
  String get closeMissing => 'Eksik';

  @override
  String get closeTooMuchDrawer => 'Çekmecede fazla';

  @override
  String get closeTooMuchCash => 'Fazla nakit';

  @override
  String get closeCountDrawer => 'Çekmeceyi say';

  @override
  String get closeCountCash => 'Nakdi say';

  @override
  String closeStep(int step, int total) {
    return 'Adım $step/$total';
  }

  @override
  String get closeExpectedDrawer => 'Çekmecede beklenen';

  @override
  String get closeExpectedCash => 'Beklenen nakit';

  @override
  String get closeCounted => 'Sayılan';

  @override
  String get closeNext => 'İleri';

  @override
  String get closeLeaveInDrawer => 'Çekmecede bırak';

  @override
  String get closeFloatForTomorrow => 'Yarın için bozuk para';

  @override
  String get closeDifferenceToExpected => 'Beklenenle fark';

  @override
  String get closeLeaveQuestionDrawer =>
      'Çekmecede ne kadar bozuk para kalsın?';

  @override
  String get closeLeaveQuestion => 'Ne kadar bozuk para kalsın?';

  @override
  String get closeMoreThanCounted => 'Sayılandan fazlası çekmecede kalamaz.';

  @override
  String get closeYouTakeOut => 'Çıkardığınız';

  @override
  String get closeBack => 'Geri';

  @override
  String get closeCloseDay => 'Günü kapat';

  @override
  String get closeDayClosed => 'Gün kapatıldı';

  @override
  String get closeDayIsClosed => 'Gün kapatıldı.';

  @override
  String get closeNoOpenDay => 'Açık gün yok.';

  @override
  String get closeNextDayStarts => 'Sonraki gün ilk fişle başlar.';

  @override
  String closeTakenOut(String amount) {
    return 'Çıkarılan: $amount';
  }

  @override
  String closeTomorrowDrawer(String amount) {
    return 'Yarın çekmecede $amount bozuk para olacak.';
  }

  @override
  String closeTomorrow(String amount) {
    return 'Yarın $amount bozuk para olacak.';
  }

  @override
  String closeClosedBy(String name, String time) {
    return '$name tarafından $time saatinde kapatıldı';
  }

  @override
  String get closePrintReport => 'Raporu yazdır';

  @override
  String get closeToKassa => 'Kasaya dön';

  @override
  String get closeReportPrinted => 'Rapor yazdırıldı.';

  @override
  String get closeTitle => 'Gün sonu';

  @override
  String get closeDay => 'Gün';

  @override
  String get closeMonth => 'Ay';

  @override
  String get closePastDays => 'Önceki günler';

  @override
  String get closePastDaysNone => 'Henüz kapatılmış gün yok.';

  @override
  String get closePastDaysMore => 'Daha eski günleri göster';

  @override
  String get closeClosedPill => 'Kapatıldı';

  @override
  String get closeLoadFailed => 'Olmadı. Lütfen bu bölümü yeniden açın.';

  @override
  String get closeDrawer => 'Para çekmecesi';

  @override
  String get closeCash => 'Nakit';

  @override
  String get closeFloatMorning => 'Sabahki bozuk para';

  @override
  String get closeStillOpen => 'Henüz açık';

  @override
  String get closeCashTakings => 'Nakit gelir';

  @override
  String closeDeposited(String reason) {
    return 'Giriş: $reason';
  }

  @override
  String closeWithdrawn(String reason) {
    return 'Çıkış: $reason';
  }

  @override
  String get closeDifference => 'Fark';

  @override
  String get closeIncome => 'Gelirler';

  @override
  String get closeTotal => 'Toplam';

  @override
  String get closeTax => 'Vergi';

  @override
  String get closeRevenue => 'Ciro';

  @override
  String get closeOfWhichVat => 'KDV tutarı';

  @override
  String closeVatRate(int percent) {
    return 'KDV $percent %';
  }

  @override
  String get closeDepositNoVat => 'Depozito, KDV\'siz';

  @override
  String get closeForgotten => 'Son gün henüz kapatılmadı.';

  @override
  String get closeNow => 'Şimdi kapat';

  @override
  String get dateMonthShortJanuary => 'Oca';

  @override
  String get dateMonthShortFebruary => 'Şub';

  @override
  String get dateMonthShortMarch => 'Mar';

  @override
  String get dateMonthShortApril => 'Nis';

  @override
  String get dateMonthShortMay => 'May';

  @override
  String get dateMonthShortJune => 'Haz';

  @override
  String get dateMonthShortJuly => 'Tem';

  @override
  String get dateMonthShortAugust => 'Ağu';

  @override
  String get dateMonthShortSeptember => 'Eyl';

  @override
  String get dateMonthShortOctober => 'Eki';

  @override
  String get dateMonthShortNovember => 'Kas';

  @override
  String get dateMonthShortDecember => 'Ara';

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
  String get closeMonthlyReport => 'Aylık rapor';

  @override
  String get closeReport => 'Rapor';

  @override
  String get closePeriod => 'Dönem';

  @override
  String closeFirstMonthlyReport(String date) {
    return 'İlk aylık rapor $date tarihinden itibaren hazır.';
  }

  @override
  String closeDayMonth(int day, String month) {
    return '$day $month';
  }

  @override
  String get closeNoReceiptsInPeriod => 'Bu dönemde fiş yok.';

  @override
  String get closeRangeHint => 'Önce ilk aya, sonra son aya dokunun.';

  @override
  String closeMonthAvailableHint(String month, String date) {
    return '$month, ay bittiğinde $date tarihinden itibaren hazır.';
  }

  @override
  String get closeTestMode => 'Test modu';

  @override
  String get closePeriodPrinted => 'Rapor yazdırıldı.';

  @override
  String get closeSignatureYear => 'İmzanın yıllık fişi';

  @override
  String get closeSignatureMonth => 'İmzanın aylık fişi';

  @override
  String get closeSignatureComes => 'Sonraki fişle kendiliğinden gelir.';

  @override
  String closeSignatureCreated(String date, String time, int number) {
    return '$date tarihinde $time saatinde oluşturuldu, Fiş No. $number';
  }

  @override
  String get closePrint => 'Yazdır';

  @override
  String get closeDays => 'Günler';

  @override
  String get closeMonths => 'Aylar';

  @override
  String get closeScreenOnly => 'yalnızca ekranda, kâğıtta değil';

  @override
  String get closeAlsoOnPaper => 'kâğıtta da yer alır';

  @override
  String get closeOneMonth => 'Tek ay';

  @override
  String get closeFromTo => 'Başlangıç – bitiş';

  @override
  String get closeYearBefore => 'Önceki yıl';

  @override
  String get closeYearAfter => 'Sonraki yıl';

  @override
  String get closeNoPrinter => 'Yazıcı kurulmadı.';

  @override
  String get settingsTitle => 'Ayarlar';

  @override
  String settingsRegisterAt(String business) {
    return '$business – Kassa 1';
  }

  @override
  String get settingsDevices => 'Bu kasadaki cihazlar';

  @override
  String get settingsDrawer => 'Para çekmecesi';

  @override
  String get settingsDrawerHelp => 'Para çekmecesi yoksa kapatın.';

  @override
  String get settingsDeviceTest => 'Cihazları test et';

  @override
  String get settingsDeviceTestHelp => 'Test baskısı, çekmeceyi açma.';

  @override
  String get settingsDisplay => 'Görünüm';

  @override
  String get settingsImages => 'Resimli ürünler';

  @override
  String get settingsImagesHelp => 'Fotoğraflı büyük düğmeler.';

  @override
  String get settingsView => 'Tema';

  @override
  String get settingsViewHelp =>
      'Koyu tema akşamları ve karanlık ortamlarda daha rahattır.';

  @override
  String get settingsThemeSystem => 'Tablet gibi';

  @override
  String get settingsThemeLight => 'Açık';

  @override
  String get settingsThemeDark => 'Koyu';

  @override
  String get settingsRegister => 'Kasa';

  @override
  String get settingsVoidChef => 'Yalnızca yönetici iptal edebilir';

  @override
  String get settingsVoidChefHelp => 'Çalışanlar bu durumda fiş iptal edemez.';

  @override
  String get settingsPayments => 'Ödeme';

  @override
  String get settingsSplitPayment => 'Bir kısmı nakit, kalanı kart';

  @override
  String get settingsCardTip => 'Kartla ödemede bahşiş';

  @override
  String get settingsDiscount => 'İndirim';

  @override
  String get settingsOpenAmount => 'Serbest tutar';

  @override
  String get settingsAccessOff => 'Kapalı';

  @override
  String get settingsAccessAll => 'Herkes';

  @override
  String get settingsAccessChef => 'Yalnızca yönetici';

  @override
  String get settingsKind => 'Kasa türü';

  @override
  String get settingsKindImbiss => 'Büfe';

  @override
  String get settingsKindImbissHelp => 'Fişi kes ve hemen tahsil et';

  @override
  String get settingsKindRestaurant => 'Restoran';

  @override
  String get settingsKindRestaurantHelp => 'Masalar ve açık siparişler';

  @override
  String settingsKindBlocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sipariş açık. Önce ödeme alın veya iptal edin.',
      one: '1 sipariş açık. Önce ödeme alın veya iptal edin.',
    );
    return '$_temp0';
  }

  @override
  String get settingsKindPlanLocked =>
      'Restoran ayrı bir pakettir. Sağlayıcınıza sorun.';

  @override
  String settingsKindPlanPending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Paketiniz Büfe. $count açık sipariş ödenince veya iptal edilince kasa Büfe\'ye geçer.',
      one: 'Paketiniz Büfe. Açık sipariş ödenince veya iptal edilince kasa Büfe\'ye geçer.',
    );
    return '$_temp0';
  }

  @override
  String get settingsKindPlanRestaurant =>
      'Paketiniz Restoran. Tek bir kasayı Büfe olarak ayarlayabilirsiniz, örneğin paket servis tezgâhında.';

  @override
  String get settingsTables => 'Masalar';

  @override
  String get settingsTableCount => 'Masa sayısı';

  @override
  String get settingsOrderCancel => 'Verilen siparişi iptal etme';

  @override
  String get settingsDepositReturn => 'Depozito iadesi';

  @override
  String get settingsVoucher => 'Hediye çeki';

  @override
  String get settingsVoucherInfo => 'Hediye çeki sat ve kullan';

  @override
  String get settingsInvoice => 'Firmaya fatura';

  @override
  String get settingsInvoiceInfo => 'Fişi müşterinin adı ve adresiyle yazdır';

  @override
  String get settingsReceiptTitle => 'Müşteri fişi';

  @override
  String get settingsReceiptAlways => 'Her zaman yazdır';

  @override
  String get settingsReceiptAlwaysInfo => 'Her satıştan sonra, eskisi gibi';

  @override
  String get settingsReceiptBoth => 'Yazdır ve dijital';

  @override
  String get settingsReceiptBothInfo => 'Yazdır ve ayrıca QR kodu göster';

  @override
  String get settingsReceiptDigital => 'Dijital, istenirse yazdır';

  @override
  String get settingsReceiptDigitalInfo =>
      'QR kodu göster, yalnızca dokununca yazdır';

  @override
  String get settingsReceiptNeedsServer =>
      'Yalnızca Kassa sunucuya bağlıyken çalışır.';

  @override
  String get settingsReceiptQrHint => 'Müşteri QR kodu ekranda görebilmelidir.';

  @override
  String settingsVersion(String version) {
    return 'Kassa sürüm $version';
  }

  @override
  String get kitchenTitle => 'MUTFAK';

  @override
  String get kitchenVoided => 'İPTAL';

  @override
  String get kitchenCopy => 'KOPYA';

  @override
  String get kitchenSample => 'DENEME';

  @override
  String kitchenTable(int number) {
    return 'Masa $number';
  }

  @override
  String kitchenCounter(int number) {
    return 'Tezgâh $number';
  }

  @override
  String kitchenMovedTo(String from, String to) {
    return '$from artık $to';
  }

  @override
  String get settingsKitchen => 'Mutfak';

  @override
  String get settingsKitchenMode => 'Mutfak fişi';

  @override
  String get settingsKitchenOff => 'Kapalı';

  @override
  String get settingsKitchenAtReceiptPrinter => 'Fiş yazıcısında';

  @override
  String get settingsKitchenAtKitchenPrinter => 'Mutfak yazıcısında';

  @override
  String get settingsKitchenLanguage => 'Mutfak fişinin dili';

  @override
  String get settingsKitchenNoPrinter =>
      'Mutfak yazıcısı kurulmamış. Mutfak fişi yazdırılmaz.';

  @override
  String get settingsKitchenCategories => 'Mutfak için kategoriler';

  @override
  String get settingsKitchenCategoryOn => 'mutfak fişine yazılır';

  @override
  String get settingsKitchenCategoryOff => 'mutfak fişine yazılmaz';

  @override
  String get settingsKitchenPreview => 'Önizleme';

  @override
  String get settingsKitchenSample => 'Örnek yazdır';

  @override
  String get settingsKitchenSamplePrinting => 'Yazdırılıyor…';

  @override
  String get settingsKitchenSamplePrinted => 'Örnek yazdırıldı.';

  @override
  String get kassaKitchenNotPrinted => 'Mutfak fişi yazdırılmadı';

  @override
  String get kassaKitchenPrint => 'Mutfak fişini yazdır';

  @override
  String get kassaKitchenPrinting => 'Mutfak fişi yazdırılıyor…';

  @override
  String get kassaKitchenPrinted => 'Mutfak fişi yazdırıldı.';

  @override
  String get bonsKitchenNothing => 'Bu fişte mutfak için bir şey yok.';

  @override
  String get settingsKitchenNoReceiptPrinter =>
      'Fiş yazıcısı kurulmamış. Mutfak fişi yazdırılmaz.';

  @override
  String kassaKitchenLateMore(int count) {
    return 'Yazdırılmayan diğer mutfak fişleri: $count';
  }

  @override
  String get kassaKitchenDismiss => 'Gizle';

  @override
  String get tipGuestPays => 'Misafir öder';

  @override
  String get tipTip => 'Bahşiş';

  @override
  String get tipNone => 'Bahşişsiz';

  @override
  String tipToTerminal(String amount) {
    return 'Terminale $amount';
  }

  @override
  String tipConfirm(String amount) {
    return 'Bahşiş $amount?';
  }

  @override
  String get tipConfirmYes => 'Evet, doğru';

  @override
  String get tipConfirmNo => 'Değiştir';

  @override
  String get tipTooLow => 'Tutar toplamdan küçük.';

  @override
  String kassaTipDone(String amount) {
    return 'bunun $amount kadarı bahşiş';
  }

  @override
  String unclearTip(String amount) {
    return 'Bunun $amount kadarı bahşiş';
  }

  @override
  String get closeReasonTip => 'Bahşiş';

  @override
  String get splitWhole => 'Tam tutar';

  @override
  String get splitPart => 'Kısmen nakit';

  @override
  String get splitCashPart => 'Nakit kısmı';

  @override
  String get splitRest => 'Kalanı kartla';

  @override
  String splitGo(String amount) {
    return 'Karta geç $amount';
  }

  @override
  String get splitNeedCash => 'Nakit kısmını girin.';

  @override
  String splitRestTooSmall(String amount) {
    return 'Kartla kalan en az $amount.';
  }

  @override
  String splitCardFailed(String amount) {
    return 'Kart ödenmedi. $amount nakit iade edin veya tekrar deneyin.';
  }

  @override
  String kassaCashPartDone(String amount) {
    return 'Nakit kısmı $amount';
  }

  @override
  String unclearCashPart(String amount) {
    return 'Nakit kısmı $amount zaten alındı.';
  }

  @override
  String unclearReturnCash(String amount) {
    return '$amount nakit iade edin.';
  }

  @override
  String bonsVoidMixedCash(String amount) {
    return '$amount nakit iade edin.';
  }

  @override
  String bonsVoidCardBack(String amount) {
    return '$amount tutarını SumUp\'ta iade edin.';
  }

  @override
  String bonsVoidCardBackTip(String amount, String tip) {
    return '$amount tutarını SumUp\'ta iade edin, bunun $tip kadarı bahşiş.';
  }

  @override
  String bonsVoidCashIn(String amount) {
    return '$amount nakit geri alırsınız.';
  }

  @override
  String bonsVoidVoucherBack(String code, String amount) {
    return '$code hediye çeki $amount geri alır.';
  }

  @override
  String bonsVoidVoucherSold(String code) {
    return '$code hediye çeki bundan sonra geçersiz olur. Lütfen çek fişini geri alın.';
  }

  @override
  String get discountTitle => 'İndirim';

  @override
  String discountOn(String what) {
    return 'İndirim: $what';
  }

  @override
  String get discountWholeReceipt => 'tüm fiş';

  @override
  String get discountReason => 'Neden';

  @override
  String get discountReasonRegular => 'Müdavim';

  @override
  String get discountReasonStaff => 'Personel';

  @override
  String get discountReasonComplaint => 'Şikayet';

  @override
  String get discountReasonPromotion => 'Kampanya';

  @override
  String get discountReasonInvitation => 'İkram';

  @override
  String get discountHeight => 'Ne kadar';

  @override
  String get discountAmount => 'Tutar';

  @override
  String get discountNew => 'Yeni';

  @override
  String get discountRemove => 'Kaldır';

  @override
  String get discountApply => 'Uygula';

  @override
  String get discountLineHint => 'Tek bir satır için fişteki satıra dokunun.';

  @override
  String discountRowPercent(int percent, String reason) {
    return '−$percent % $reason';
  }

  @override
  String discountRowAmount(String reason) {
    return 'İndirim $reason';
  }

  @override
  String get openAmountTitle => 'Serbest tutar';

  @override
  String get openAmountAmount => 'Tutar';

  @override
  String get openAmountTax => 'KDV oranı';

  @override
  String get openAmountAdd => 'Fişe ekle';

  @override
  String get openAmountNeedTax => 'Vergi oranı seçin';

  @override
  String openAmountLine(int percent) {
    return 'Çeşitli $percent %';
  }

  @override
  String get closeDiscounts => 'İndirimler';

  @override
  String get closeCardTip => 'Kart bahşişi';

  @override
  String get closeCardAccount => 'Kart hesabına';

  @override
  String get bonsSubtotal => 'Ara toplam';

  @override
  String get bonsTipIncluded => 'bunun bahşişi';

  @override
  String get kassaMore => 'Daha fazla';

  @override
  String get kassaDepositReturn => 'Depozito iadesi';

  @override
  String get depositReturnTotal => 'İade';

  @override
  String get depositReturnAdd => 'Fişe ekle';

  @override
  String kassaPayOut(String amount) {
    return 'Nakit iade $amount';
  }

  @override
  String get kassaDepositReturnDenied =>
      'Depozito iadesi sizin için açık değil.';

  @override
  String get kassaPayOutDone => 'Geri öde';

  @override
  String get kassaVoucher => 'Hediye çeki';

  @override
  String get voucherSell => 'Sat';

  @override
  String get voucherCheck => 'Kontrol et';

  @override
  String get voucherOther => 'Başka tutar';

  @override
  String get voucherAdd => 'Fişe ekle';

  @override
  String voucherRange(String min, String max) {
    return '$min ile $max arası';
  }

  @override
  String get voucherNotWithRedeem => 'Bu fiş bir hediye çekiyle ödeniyor.';

  @override
  String get voucherCode => 'Kod';

  @override
  String get voucherValue => 'Değer';

  @override
  String get voucherBalance => 'Bakiye';

  @override
  String get voucherUnknown => 'Kasa bu hediye çekini tanımıyor.';

  @override
  String get voucherReadFailed => 'Olmadı. Lütfen tekrar deneyin.';

  @override
  String get voucherStateActive => 'Geçerli';

  @override
  String get voucherStateEmpty => 'Bitti';

  @override
  String get voucherStateVoided => 'İptal edildi';

  @override
  String get voucherStateOverdrawn => 'Eksi bakiye';

  @override
  String get voucherIsTest => 'Test hediye çeki';

  @override
  String get voucherMoveSale => 'Satıldı';

  @override
  String get voucherMoveRedeem => 'Kullanıldı';

  @override
  String get voucherMoveVoidSale => 'Satış iptal edildi';

  @override
  String get voucherMoveVoidRedeem => 'Kullanım iptal edildi';

  @override
  String get voucherMoveOther => 'Diğer kayıt';

  @override
  String get voucherPrint => 'Hediye çekini yazdır';

  @override
  String get bonsVoidVoucherRedeemed =>
      'Hediye çeki zaten kullanıldı. Bu fiş iptal edilemez.';

  @override
  String get bonsVoucherPrinted => 'Hediye çeki yazdırıldı';

  @override
  String get kassaPayVoucher => 'Hediye çeki';

  @override
  String get voucherRedeemTitle => 'Hediye çeki kullan';

  @override
  String get voucherDue => 'Ödenecek';

  @override
  String get voucherUse => 'Kullanılacak';

  @override
  String get voucherLeft => 'Çekte kalan';

  @override
  String voucherRedeemAll(String amount) {
    return '$amount kullan';
  }

  @override
  String voucherRedeemPart(String amount, String rest) {
    return '$amount kullan, kalan $rest';
  }

  @override
  String get voucherEmpty => 'Bu hediye çeki bitti.';

  @override
  String get voucherVoided => 'Bu hediye çeki iptal edildi.';

  @override
  String get voucherTestOnly => 'Bu bir test hediye çeki.';

  @override
  String get voucherLiveOnly => 'Bu hediye çeki test modunda geçerli değil.';

  @override
  String get voucherAlreadyOnReceipt => 'Bu hediye çeki zaten fişte.';

  @override
  String get kassaDue => 'Kalan ödeme';

  @override
  String get kassaFinishVoucher => 'Hediye çekiyle tamamla';

  @override
  String get kassaPaidByVoucher => 'Hediye çekiyle ödendi';

  @override
  String get voucherChanged => 'Bakiye değişti. Lütfen tekrar kontrol edin.';

  @override
  String unclearVoucherPart(String amount) {
    return 'Hediye çekiyle $amount';
  }

  @override
  String voucherWithCode(String code) {
    return 'Hediye çeki $code';
  }

  @override
  String get invoiceButton => 'Şirkete fatura';

  @override
  String get invoiceRecipient => 'Fatura alıcısı';

  @override
  String get invoicePrint => 'Faturayı yazdır';

  @override
  String get invoiceChange => 'Değiştir';

  @override
  String get invoicePrinted => 'Fatura yazdırıldı.';

  @override
  String get invoiceHint400 =>
      '400 € üzeri: Fatura için müşterinin adı ve adresi gerekir.';

  @override
  String get customerPickerTitle => 'Kurumsal müşteri seç';

  @override
  String get customerAll => 'Tümü';

  @override
  String get customerNew => 'Yeni müşteri';

  @override
  String get customerEmpty => 'Henüz kayıtlı kurumsal müşteri yok.';

  @override
  String get customerFormTitle => 'Fatura bilgileri';

  @override
  String get customerName => 'Şirket adı';

  @override
  String get customerAddress1 => 'Sokak ve numara';

  @override
  String get customerAddress2 => 'Posta kodu ve şehir';

  @override
  String get customerVatId => 'KDV numarası (varsa)';

  @override
  String get customerKeep => 'Kurumsal müşteri olarak kaydet';

  @override
  String get customerSave => 'Uygula';

  @override
  String get customerCancel => 'Vazgeç';

  @override
  String get customerSaveFailed => 'Olmadı. Lütfen tekrar deneyin.';

  @override
  String get customerNameMissing => 'Lütfen adı girin.';

  @override
  String get customerAddressMissing => 'Lütfen adresi girin.';

  @override
  String get customerVatIdMissing =>
      '10.000 € üzerinde faturada müşterinin KDV numarası gerekir.';

  @override
  String get customerTooLong => 'Metin çok uzun.';

  @override
  String get kassaReceiptQrCaption => 'Fişi telefonla alın';

  @override
  String get kassaPrintReceiptNow => 'Fişi yazdır';

  @override
  String get kassaReceiptOfflinePrinted => 'İnternet yok, fiş yazdırılıyor.';

  @override
  String get kassaReceiptOfflineLater =>
      'İnternet yok: Dijital fiş daha sonra görüntülenebilir.';

  @override
  String get bonsDeliveryTitle => 'Fiş';

  @override
  String get bonsDeliveryPrinted => 'Yazdırıldı';

  @override
  String get bonsDeliveryDigital => 'Dijital sunuldu';

  @override
  String get closeVoucherPaid => 'Hediye çekiyle ödenen';

  @override
  String get closeVoucherSold => 'Satılan hediye çekleri';

  @override
  String get closeDepositReturn => 'Depozito iadesi';

  @override
  String get closeTaxVouchers => 'bunun hediye çekleri';

  @override
  String get bonsPaymentVoucher => 'Hediye çeki';

  @override
  String get bonsFilterVoucher => 'Hediye çeki';

  @override
  String get bonsCashPaidOut => 'Nakit ödendi';

  @override
  String get bonsVoucherLeft => 'Kalan bakiye';

  @override
  String get tablesInstantSale => 'Hızlı satış';

  @override
  String get tablesNewCounterOrder => 'Yeni tezgâh siparişi';

  @override
  String tablesTable(int number) {
    return 'Masa $number';
  }

  @override
  String tablesCounter(int number) {
    return 'Tezgâh $number';
  }

  @override
  String tablesSince(String time) {
    return 'Açılış $time';
  }

  @override
  String get tablesNotOrdered => 'Sipariş verilmedi';

  @override
  String get tablesKitchenMissing => 'Mutfak fişi eksik';

  @override
  String tablesHandheldReceiptMissing(int number, String name) {
    return 'El cihazından $name için $number numaralı fiş yazdırılmadı.';
  }

  @override
  String tablesHandheldReceiptMissingPlain(int number) {
    return 'El cihazından $number numaralı fiş yazdırılmadı.';
  }

  @override
  String get tablesInterim => 'Ara hesap';

  @override
  String get tablesCardPending => 'Kartlı ödeme açık';

  @override
  String get tablesBackToTables => 'Masalar';

  @override
  String get closeOrders => 'Siparişler';

  @override
  String get closeOpenOrders => 'Açık siparişler';

  @override
  String closeOpenOrdersHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sipariş açık kalıyor ve yarın yine burada olacak.',
      one: '1 sipariş açık kalıyor ve yarın yine burada olacak.',
    );
    return '$_temp0';
  }

  @override
  String get closeCancelledBefore => 'Hesaptan önce iptal edilen';

  @override
  String get orderOrdered => 'Sipariş verildi';

  @override
  String get orderNew => 'Yeni';

  @override
  String orderRound(int round, String time) {
    return '$round. tur, $time';
  }

  @override
  String get orderPlace => 'Sipariş ver';

  @override
  String get orderPay => 'Öde';

  @override
  String orderLinePaid(int count) {
    return '$count ödendi';
  }

  @override
  String get orderNewEmpty => 'Henüz yeni bir şey yok';

  @override
  String get orderClearNew => 'Temizle';

  @override
  String get orderNewCleared => 'Yeni satırlar kaldırıldı';

  @override
  String orderKitchenMissing(String name) {
    return '$name için bir mutfak fişi yazdırılmadı. Lütfen mutfağa bakın.';
  }

  @override
  String get orderKitchenPrint => 'Yazdır';

  @override
  String get orderRoundReprint => 'Mutfak fişi tekrar';

  @override
  String get orderReasonWrongEntry => 'Yanlış girildi';

  @override
  String get orderReasonGuestDeclined => 'Misafir artık istemiyor';

  @override
  String get orderReasonSoldOut => 'Tükendi';

  @override
  String get orderReasonComplaint => 'Şikâyet';

  @override
  String get orderReasonNotPaid => 'Ödenmedi';

  @override
  String get orderCancelTitle => 'İptal et';

  @override
  String orderCancelOpenCount(int count) {
    return '$count açık';
  }

  @override
  String get orderCancelQuantity => 'Adet';

  @override
  String get orderCancelReason => 'Neden';

  @override
  String get orderCancelConfirm => 'İptal et';

  @override
  String get orderCancelAllOpen => 'Açık olanların hepsini iptal et';

  @override
  String orderCancelAllQuestion(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Açık $count ürünün hepsi iptal edilsin mi?',
      one: 'Açık ürün iptal edilsin mi?',
    );
    return '$_temp0 Bu geri alınamaz.';
  }

  @override
  String orderCancelAllNew(int count, String lines) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '“Yeni” altındaki $count satır da kalkar: $lines.',
      one: '“Yeni” altındaki 1 satır da kalkar: $lines.',
    );
    return '$_temp0';
  }

  @override
  String get orderCancelAllConfirm => 'Hepsini iptal et';

  @override
  String get orderCancelBack => 'Geri';

  @override
  String get orderCancelChefOnly =>
      'Verilen siparişi yalnızca yönetici iptal edebilir.';

  @override
  String get orderPayAll => 'Hepsi';

  @override
  String get orderPayAllHint => 'Açık olanların hepsi tek fişte';

  @override
  String get orderPaySplit => 'Ayrı';

  @override
  String get orderPaySplitHint => 'Ürün ürün birkaç fişe';

  @override
  String get orderSplitTitle => 'Ayrı öde';

  @override
  String get orderSplitTable => 'Masada';

  @override
  String get orderSplitBill => 'Bu hesap';

  @override
  String get orderSplitTakeAll => 'Hepsi';

  @override
  String get orderSplitContinue => 'İleri';

  @override
  String get orderSplitBack => 'Geri';

  @override
  String get orderSplitTableEmpty => 'Hepsi bu hesapta.';

  @override
  String get orderSplitBillEmpty => 'Masadaki bir ürüne dokunun, buraya gelir.';

  @override
  String orderSplitRow(
    int quantity,
    String details,
    String amount,
    String column,
    String target,
  ) {
    return '$quantity adet $details, $amount euro, $column. Dokununca gideceği yer: $target';
  }

  @override
  String get orderPayBack => 'Geri';

  @override
  String get orderPayNextBill => 'Sonraki hesap';

  @override
  String get orderPayDone => 'Bitti';

  @override
  String get orderPayChanged => 'Bu sipariş değişti. Lütfen yeniden seçin.';

  @override
  String unclearOrderUnreadable(String name) {
    return 'Fiş artık oluşturulamıyor. Hayır\'ı seçin: $name açık kalır ve yeniden tahsil edilebilir. Para SumUp\'a ulaştıysa önce SumUp uygulamasında iade edin.';
  }

  @override
  String unclearOrderEffectPaidPrint(String name) {
    return 'Kassa fişi kartla ödeme olarak kaydeder ve yazdırır. $name ürünleri böylece ödenmiş olur.';
  }

  @override
  String unclearOrderEffectPaid(String name) {
    return 'Kassa fişi kartla ödeme olarak kaydeder. $name ürünleri böylece ödenmiş olur.';
  }

  @override
  String unclearOrderEffectOpen(String name) {
    return 'Kassa ödemeyi iptal eder. $name açık kalır ve yeniden tahsil edilebilir; mevcut fiş olduğu gibi kalır.';
  }

  @override
  String get orderInterim => 'Ara hesap';

  @override
  String get orderMoveTable => 'Masa değiştir';

  @override
  String get orderOrderFirst => 'Önce sipariş verin.';

  @override
  String get orderNothingOpen => 'Açık bir şey yok.';

  @override
  String get orderInterimPrinting => 'Ara hesap yazdırılıyor …';

  @override
  String get orderInterimPrinted => 'Ara hesap yazdırıldı.';

  @override
  String get orderInterimNotRecorded =>
      'Ara hesap yazdırıldı ama kayda geçmedi.';

  @override
  String get orderInterimFailed =>
      'Ara hesap yazdırılamadı. Lütfen tekrar deneyin.';

  @override
  String get orderMoveNoFreeTable => 'Boş masa yok.';

  @override
  String get bonsTabReceipts => 'Fişler';

  @override
  String get bonsTabOrders => 'Siparişler';

  @override
  String get bonsOrderOpen => 'açık';

  @override
  String get bonsOrderPaid => 'ödendi';

  @override
  String get bonsOrderCancelled => 'iptal edildi';

  @override
  String get bonsOrdersNone => 'Bugün henüz sipariş yok.';

  @override
  String get bonsOrderNothingSelected =>
      'Kaydını görmek için bir siparişe dokunun.';

  @override
  String get bonsLogOpened => 'Açıldı';

  @override
  String bonsLogRound(int round, String lines) {
    return '$round. tur: $lines';
  }

  @override
  String bonsLogCancelled(String lines, String reason) {
    return 'İptal edildi: $lines, $reason';
  }

  @override
  String bonsLogInterim(String amount) {
    return 'Ara hesap $amount';
  }

  @override
  String bonsLogMoved(String from, String to) {
    return '$from artık $to';
  }

  @override
  String bonsLogPaid(int number, String amount) {
    return '$number numaralı fişle ödendi: $amount';
  }

  @override
  String bonsLogPaymentVoided(int number) {
    return '$number numaralı fiş iptal edildi';
  }

  @override
  String get bonsLogReopened => 'Yeniden açıldı';

  @override
  String get bonsLogClosed => 'Kapandı';

  @override
  String get bonsLogOther => 'Diğer kayıt';

  @override
  String get bonsLogBack => 'Kayda dön';

  @override
  String bonsVoidReopensAt(String name) {
    return 'Ürünler bundan sonra yeniden açık olur: $name.';
  }

  @override
  String get bonsVoidReopensCounter =>
      'Ürünler bundan sonra tezgâhta sipariş olarak yeniden açık olur.';

  @override
  String get kitchenStationBar => 'BAR';

  @override
  String get kitchenStationSchank => 'İÇECEK TEZGÂHI';

  @override
  String get kitchenStationGrill => 'IZGARA';

  @override
  String get kitchenStationPizza => 'PİZZA';

  @override
  String get kitchenStationSushi => 'SUŞİ';

  @override
  String get kitchenStationCold => 'SOĞUK MUTFAK';

  @override
  String get kitchenStationDessert => 'TATLI';

  @override
  String get kitchenStationKitchen2 => 'MUTFAK 2';

  @override
  String kitchenCourseHold(int number) {
    return '$number. SERVİS: BEKLET';
  }

  @override
  String get kitchenCall => 'HAZIRLA';

  @override
  String kitchenCourse(int number) {
    return '$number. servis';
  }

  @override
  String get stationKitchen => 'Mutfak';

  @override
  String get stationBar => 'Bar';

  @override
  String get stationSchank => 'İçecek tezgâhı';

  @override
  String get stationGrill => 'Izgara';

  @override
  String get stationPizza => 'Pizza';

  @override
  String get stationSushi => 'Suşi';

  @override
  String get stationCold => 'Soğuk mutfak';

  @override
  String get stationDessert => 'Tatlı';

  @override
  String get stationKitchen2 => 'Mutfak 2';

  @override
  String stationSlipMissing(String station) {
    return 'Mutfak fişi eksik: $station';
  }

  @override
  String stationNotPrinted(String stations) {
    return 'Mutfak fişi yazdırılmadı: $stations';
  }

  @override
  String stationSlipMissingHint(String name, String station) {
    return '$name için bir mutfak fişi yazdırılmadı. Lütfen $station istasyonuna bakın.';
  }

  @override
  String get stationAdd => 'Başka istasyon';

  @override
  String get stationSheetTitle => 'İstasyon';

  @override
  String get stationPrints => 'Yazdırır';

  @override
  String get stationOwnPrinter => 'Kendi yazıcısı';

  @override
  String get stationNoPrinter =>
      'Yazıcı kurulmamış. Bu istasyondan mutfak fişi yazdırılmaz.';

  @override
  String get stationRemove => 'İstasyonu kaldır';

  @override
  String stationRemoveQuestion(String name) {
    return '$name istasyonu kaldırılsın mı? Kategorileri tekrar mutfağa ait olur. Bu istasyonun hâlâ eksik olan mutfak fişleri gizlenir.';
  }

  @override
  String get stationRemoveConfirm => 'Kaldır';

  @override
  String get stationRemoveBack => 'Geri';

  @override
  String stationRemoveBlocked(int count) {
    return 'Bu, hiçbir sipariş açık kalmayınca yapılabilir. Açık: $count.';
  }

  @override
  String get stationNone => 'Fiş yok';

  @override
  String get stationCategories => 'Kategori başına istasyon';

  @override
  String get courseSetting => 'Servisler';

  @override
  String get courseSettingHelp =>
      'Başlangıç ve ana yemek birlikte sipariş edilir. Mutfak, siz başlatana kadar bekler.';

  @override
  String courseBlocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count siparişte bir servis hâlâ bekliyor. Önce başlatın.',
      one: '1 siparişte bir servis hâlâ bekliyor. Önce başlatın.',
    );
    return '$_temp0';
  }

  @override
  String get courseNext => 'Sonraki servis';

  @override
  String courseNumber(int n) {
    return '$n. servis';
  }

  @override
  String courseWaitingMark(int n) {
    return 'bekliyor · $n. servis';
  }

  @override
  String get courseRemove => 'Ayırıcıyı kaldır';

  @override
  String courseCall(int n) {
    return '$n. servisi başlat';
  }

  @override
  String courseWaiting(int n) {
    return '$n. servis bekliyor';
  }

  @override
  String courseCalledLog(int n) {
    return '$n. servis başlatıldı';
  }

  @override
  String get courseCallFailed =>
      'Başlatma kaydedilmedi. Lütfen tekrar deneyin.';

  @override
  String get soldOutToday => 'Bugün tükendi';

  @override
  String get soldOutBack => 'Yeniden var';

  @override
  String get soldOutLabel => 'Tükendi';

  @override
  String get soldOutLockToday => 'Bugün için kapat';

  @override
  String soldOutCloseHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ürün bugün tükendi, yarın yeniden var.',
      one: '$count ürün bugün tükendi, yarın yeniden var.',
    );
    return '$_temp0';
  }

  @override
  String get soldOutLockFailed => 'İptal edildi. Ürün kapatılmadı.';

  @override
  String openOrdersNotice(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sipariş açık',
      one: '$count sipariş açık',
    );
    return '$_temp0';
  }

  @override
  String get openOrdersOpen => 'Aç';

  @override
  String get openOrdersBack => 'Kasaya dön';

  @override
  String orderDoneToast(String name) {
    return '$name tamamlandı.';
  }

  @override
  String get roomSectionTitle => 'Bölümler';

  @override
  String get roomEmptyHint => 'Birden fazla bölüm mü var? İlkini ekleyin.';

  @override
  String get roomAdd => 'Bölüm ekle';

  @override
  String get roomSheetTitle => 'Bölüm';

  @override
  String get roomFirstTable => 'İlk masa';

  @override
  String get roomCount => 'Adet';

  @override
  String roomRange(int first, int last) {
    return 'Masa $first - $last';
  }

  @override
  String roomRangeOne(int number) {
    return 'Masa $number';
  }

  @override
  String get roomRemove => 'Bölümü kaldır';

  @override
  String roomRemoveQuestion(String name) {
    return '$name bölümü kaldırılsın mı?';
  }

  @override
  String get roomRemoveConfirm => 'Kaldır';

  @override
  String get roomRemoveBack => 'Geri';

  @override
  String roomRemoveBlocked(int count) {
    return 'Bu, bu bölümde hiçbir sipariş açık kalmayınca yapılabilir. Açık: $count.';
  }

  @override
  String get roomTablesHint => 'Masalar bölümlerde ayarlanır.';

  @override
  String get roomNameLokal => 'Salon';

  @override
  String get roomNameGastgarten => 'Bahçe';

  @override
  String get roomNameTerrasse => 'Teras';

  @override
  String get roomNameBar => 'Bar';

  @override
  String get roomNameSaal => 'Büyük salon';

  @override
  String get roomNameStueberl => 'Küçük oda';

  @override
  String get roomNameWintergarten => 'Kış bahçesi';

  @override
  String get roomNameOben => 'Üst kat';

  @override
  String get roomNameKeller => 'Bodrum katı';

  @override
  String get roomNameNebenraum => 'Yan oda';

  @override
  String roomTabBusy(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count masa dolu',
      one: '1 masa dolu',
    );
    return '$name, $_temp0';
  }

  @override
  String get planArrange => 'Yerleştir';

  @override
  String get planArrangeDone => 'Bitti';

  @override
  String get planArrangeHint => 'Masaya dokunun, sonra yerine dokunun.';

  @override
  String get planNoSpace => 'Burada yer yok.';

  @override
  String get planShapeSquare => 'Kare';

  @override
  String get planShapeRound => 'Yuvarlak';

  @override
  String get planShapeWide => 'Yatay';

  @override
  String get planShapeTall => 'Dikey';

  @override
  String get planTakeOut => 'Plandan çıkar';

  @override
  String get planSelected => 'seçili';

  @override
  String planCell(int column, int row) {
    return 'Sütun $column, satır $row';
  }

  @override
  String get allergenRowLabel => 'Alerjenler';

  @override
  String get allergenNotRecorded => 'Girilmedi';

  @override
  String get allergenNone => 'Yok';

  @override
  String get allergenSave => 'Kaydet';

  @override
  String get allergenSaveNone => 'Kaydet: alerjen yok';

  @override
  String get allergenReset => 'Girilmedi olarak geri al';

  @override
  String get allergenResetQuestion =>
      'Girilen alerjenler silinsin mi? Ürün yeniden “Girilmedi” olur.';

  @override
  String get allergenResetBack => 'Geri';

  @override
  String get allergenResetConfirm => 'Sil';

  @override
  String get allergenBack => 'Geri';

  @override
  String get allergenNameA => 'Gluten içeren tahıllar';

  @override
  String get allergenNameB => 'Kabuklular';

  @override
  String get allergenNameC => 'Yumurta';

  @override
  String get allergenNameD => 'Balık';

  @override
  String get allergenNameE => 'Yer fıstığı';

  @override
  String get allergenNameF => 'Soya';

  @override
  String get allergenNameG => 'Süt veya laktoz';

  @override
  String get allergenNameH => 'Sert kabuklu yemişler';

  @override
  String get allergenNameL => 'Kereviz';

  @override
  String get allergenNameM => 'Hardal';

  @override
  String get allergenNameN => 'Susam';

  @override
  String get allergenNameO => 'Sülfitler';

  @override
  String get allergenNameP => 'Acı bakla';

  @override
  String get allergenNameR => 'Yumuşakçalar';

  @override
  String get allergenPrint => 'Alerjen listesini yazdır';

  @override
  String get allergenPrinted => 'Alerjen listesi yazdırıldı.';

  @override
  String get allergenSoldOutNone =>
      '14 ana alerjenden hiçbiri yok (menüye göre)';

  @override
  String get allergenSoldOutUnknown => 'Alerjenler girilmedi';

  @override
  String get stationPrinterSearch => 'Yazıcı ara';

  @override
  String get handOverTable => 'Masayı devret';

  @override
  String get handOverCounter => 'Siparişi devret';

  @override
  String get handOverLocked => 'Kartla ödeme açık.';

  @override
  String get handOverChef => 'Yönetici yetkisi';

  @override
  String handOverDone(String name, String to) {
    return '$name artık $to sorumluluğunda.';
  }

  @override
  String get handOverFailed => 'Olmadı. Lütfen tekrar bakın.';

  @override
  String orderLogHandedOver(String from, String to) {
    return '$from kişisinden $to kişisine devredildi';
  }

  @override
  String get staffCardTitle => 'Personel';

  @override
  String get staffCardAccess => 'Dolu bir masayı kim açabilir?';

  @override
  String get staffCardAccessOwn => 'Yalnızca sorumlu kişi';

  @override
  String get staffCardLogout => 'Her siparişten sonra oturumu kapat';

  @override
  String get staffCardLogoutHelp =>
      'Sipariş verdikten ve ödeme aldıktan sonra kasa yeniden PIN ister.';

  @override
  String get staffCardTipPayout => 'Kartla bahşiş nakit olarak ödenir';

  @override
  String get staffCardTipPayoutHelp =>
      'Hesap özeti bunu “Teslim edilecek nakit” tutarından düşer.';

  @override
  String tablesNotYours(String name, String owner) {
    return '$name, $owner sorumluluğunda.';
  }

  @override
  String get tablesFilterAll => 'Tümü';

  @override
  String get tablesFilterMine => 'Benim';

  @override
  String get settlementTitle => 'Hesap özeti';

  @override
  String get settlementMine => 'Hesabım';

  @override
  String get settlementTotal => 'Toplam';

  @override
  String get settlementCardTip => 'Kartla bahşiş';

  @override
  String get settlementOpen => 'Hâlâ açık';

  @override
  String settlementOpenTables(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count masa',
      one: '1 masa',
    );
    return '$_temp0';
  }

  @override
  String get settlementHandOverAll => 'Hepsini devret';

  @override
  String get settlementPrinted => 'Hesap özeti yazdırıldı.';

  @override
  String get settlementCashDue => 'Teslim edilecek nakit';

  @override
  String settlementTipOwed(String amount) {
    return 'Hâlâ $amount bahşiş alacaksınız.';
  }

  @override
  String settlementTipOwedFor(String name, String amount) {
    return '$name hâlâ $amount bahşiş alacak.';
  }

  @override
  String get settlementStaffToday => 'Bugün personel';

  @override
  String handOverAllDone(int count, String to) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count masa',
      one: '1 masa',
    );
    return '$_temp0 artık $to sorumluluğunda.';
  }

  @override
  String handOverAllSkipped(int n) {
    return '$n tane değil: Kartla ödeme açık.';
  }

  @override
  String get setupHandheld => 'El terminali olarak bağla';

  @override
  String get setupHandheldHint => 'Kasadaki kodla';

  @override
  String get handheldScanHint =>
      'Kasadaki kodu tarayın: Ayarlar, El terminalleri, El terminali bağla.';

  @override
  String get handheldBack => 'Geri';

  @override
  String get handheldConnecting => 'Bağlanıyor …';

  @override
  String handheldPaired(String name, int number) {
    return '$name ile bağlandı. Bu cihaz El terminali $number.';
  }

  @override
  String get handheldUnreachable => 'Kasaya bu Wi-Fi ağında ulaşılamıyor.';

  @override
  String get handheldCodeExpired =>
      'Bu kod artık geçerli değil. Kasada yeni bir kod gösterin.';

  @override
  String handheldNeedsVersion(String version) {
    return 'Bu el terminali $version sürümüne ihtiyaç duyuyor.';
  }

  @override
  String get handheldCameraDenied => 'Kassa\'nın kamerayı kullanma izni yok.';

  @override
  String get handheldCameraRetry => 'Tekrar dene';

  @override
  String get handheldScanAgain => 'Tekrar tara';

  @override
  String handheldNumber(int number) {
    return 'El terminali $number';
  }

  @override
  String linkOnline(String name) {
    return '$name ile bağlı';
  }

  @override
  String get linkConnecting => 'Bağlanıyor …';

  @override
  String get linkOffline => 'Kasaya bağlantı yok';

  @override
  String get handheldCardTitle => 'El terminalleri';

  @override
  String get handheldCardHelp =>
      'Garsonlar masada telefonla sipariş alır. Kasa açık kalmalıdır.';

  @override
  String get handheldCardPair => 'El terminali bağla';

  @override
  String get handheldCardConnected => 'bağlı';

  @override
  String handheldCardLastSeen(String time) {
    return 'son görülme $time';
  }

  @override
  String get handheldCardNeverSeen => 'bağlı değil';

  @override
  String get handheldCardListenError =>
      'Kasa Wi-Fi ağında dinleyemiyor. El terminalleri şu anda bağlanamıyor.';

  @override
  String get handheldCardRemove => 'Kaldır';

  @override
  String handheldCardRemoved(int number) {
    return 'El terminali $number kaldırıldı.';
  }

  @override
  String handheldCardNowConnected(int number) {
    return 'El terminali $number bağlandı.';
  }

  @override
  String get handheldPairHint =>
      'El terminalinde Kassa\'yı açın, “El terminali olarak bağla”ya dokunun ve bu kodu tarayın.';

  @override
  String get handheldPairValid =>
      'Kod beş dakika ve tek bir cihaz için geçerlidir.';

  @override
  String get handheldPairClose => 'Kapat';

  @override
  String get handheldPairNoWifi => 'Kasa hiçbir Wi-Fi ağına bağlı değil.';

  @override
  String get handheldPairExpired => 'Kodun süresi doldu.';

  @override
  String get handheldPairNewCode => 'Yeni kod';

  @override
  String get handheldPairFailed => 'Kod oluşturulamadı.';

  @override
  String get handheldPairQr => 'El terminali bağlamak için QR kodu';

  @override
  String handheldPinPaused(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Çok fazla yanlış PIN. $n saniye kaldı.',
      one: 'Çok fazla yanlış PIN. 1 saniye kaldı.',
    );
    return '$_temp0';
  }

  @override
  String get handheldLogout => 'Çıkış yap';

  @override
  String get handheldCounterNew => 'Tezgâhta sipariş';

  @override
  String handheldSlipMissing(String name) {
    return 'Mutfak fişi eksik: $name';
  }

  @override
  String handheldNewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Yeni altında $count ürün',
      one: 'Yeni altında 1 ürün',
    );
    return '$_temp0';
  }

  @override
  String get handheldTabMenu => 'Menü';

  @override
  String handheldTabOrdered(int count) {
    return 'Sipariş verildi ($count)';
  }

  @override
  String get handheldSending => 'Gönderiliyor …';

  @override
  String handheldPlaced(String name) {
    return '$name: sipariş verildi.';
  }

  @override
  String get handheldRefusedMenuChanged =>
      'Menü değişti. Lütfen kontrol edip yeniden sipariş verin.';

  @override
  String handheldRefusedSoldOut(String names) {
    return 'Tükendi: $names.';
  }

  @override
  String handheldRefusedNotOnMenu(String names) {
    return 'Artık menüde yok: $names.';
  }

  @override
  String handheldRefusedLocked(String name) {
    return '$name için kartla ödeme sürüyor.';
  }

  @override
  String get handheldRefusedChanged => 'Masa değişti.';

  @override
  String get handheldRefusedFailed =>
      'Kasa bunu kaydedemedi. Lütfen tekrar deneyin.';

  @override
  String get handheldRefusedNotAllowed => 'Buna izin verilmiyor.';

  @override
  String get handheldRefusedNoPrinter => 'Kasada fiş yazıcısı ayarlı değil.';

  @override
  String get handheldRefusedNothing => 'Yeni altında bir şey yok.';

  @override
  String handheldLineRemoved(String name) {
    return '$name kaldırıldı.';
  }

  @override
  String handheldRefusedTableTaken(String name) {
    return '$name dolu.';
  }

  @override
  String get handheldNoAnswer =>
      'Kasadan yanıt yok. Geçerli olan ekrandaki durumdur.';

  @override
  String handheldInterimSent(String name) {
    return '$name için ara hesap kasada yazdırılıyor.';
  }

  @override
  String handheldInterimFailed(String name) {
    return '$name için ara hesap yazdırılamadı.';
  }

  @override
  String get handheldOrderedEmpty => 'Henüz sipariş yok.';

  @override
  String handheldStaleAt(String time) {
    return '$time itibarıyla durum';
  }

  @override
  String get handheldPlaceWaiting => 'Henüz mutfakta değil. Kasa bekleniyor …';

  @override
  String get handheldInDoubt =>
      'Siparişin ulaşıp ulaşmadığı, kasa yanıt verir vermez görünecek.';

  @override
  String handheldNotPlacedYet(String name) {
    return '$name henüz sipariş edilmedi. Lütfen tekrar “Sipariş ver”e dokunun.';
  }

  @override
  String handheldCheckIfPlaced(String name) {
    return 'Lütfen kasada kontrol edin: $name sipariş edildi mi?';
  }

  @override
  String get handheldNotFound =>
      'Kasa bulunamadı. Kasa açık ve aynı Wi-Fi ağında mı?';

  @override
  String get handheldSearchAgain => 'Yeniden ara';

  @override
  String get handheldRescan => 'Yeniden tara';

  @override
  String get handheldRemoved => 'Bu el terminali artık kasada kayıtlı değil.';

  @override
  String get handheldTryAgain => 'Tekrar dene';

  @override
  String get handheldSignInAgain => 'Lütfen yeniden giriş yapın.';

  @override
  String get handheldRefusedCounting =>
      'Kasa şu anda gün sonu kapanışı yapıyor. Lütfen kısa süre bekleyin.';

  @override
  String get handheldPayAtRegister => 'Lütfen kasada tahsil edin.';

  @override
  String get handheldPayTooLittle => 'Verilen tutar ödenecek tutardan az.';

  @override
  String get handheldPayOpen => 'Açık';

  @override
  String handheldSplitCount(int chosen, int open) {
    return '$chosen / $open';
  }

  @override
  String handheldSplitSum(int count) {
    return 'Bu hesap: $count adet';
  }

  @override
  String get handheldSplitLess => 'Bir adet geri';

  @override
  String get handheldPayBooking => 'Kaydediliyor …';

  @override
  String get handheldPayWaiting => 'Kasa bekleniyor …';

  @override
  String get handheldCardAtRegister => 'Kart lütfen kasada.';

  @override
  String get handheldPaidPrinting => 'Fiş kasada yazdırılıyor.';

  @override
  String get handheldPaidOfflinePrinting =>
      'İnternet yok. Fiş kasada yazdırılıyor.';

  @override
  String get handheldPaidPrintAtRegister => 'Lütfen fişi kasada yazdırın.';

  @override
  String get handheldPayNotStored =>
      'El cihazı ödemeyi kaydedemedi. Lütfen kasada tahsil edin.';

  @override
  String get handheldPaidScan => 'Misafir kodu okutur.';

  @override
  String handheldPaidTitle(String name, int number) {
    return '$name · Fiş $number';
  }

  @override
  String handheldPaidDone(String name) {
    return '$name: ödendi.';
  }

  @override
  String get handheldPayInDoubt =>
      'Ödemenin kaydedilip kaydedilmediği, kasa yanıt verir vermez görünecek.';

  @override
  String handheldPayLineSent(String name) {
    return '$name: Ödemenin kaydedilip kaydedilmediği, kasa yanıt verir vermez görünecek.';
  }

  @override
  String handheldPayLinePaid(String name, String change) {
    return '$name: ödendi. Para üstü $change';
  }

  @override
  String handheldPayLineNotPaid(String name) {
    return '$name henüz ödenmedi. Lütfen tekrar “Tamamla”ya dokunun.';
  }

  @override
  String handheldPayLineCheck(String name) {
    return 'Lütfen kasada kontrol edin: $name ödendi mi?';
  }

  @override
  String get handheldPayLineShow => 'Fişi göster';

  @override
  String get handheldPayLineOk => 'Anladım';

  @override
  String handheldPayLineMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+ $count tane daha',
    );
    return '$_temp0';
  }

  @override
  String get handheldSettlementReload => 'Yenile';

  @override
  String get handheldSettlementNoAnswer => 'Kasadan yanıt yok.';

  @override
  String get handheldSettlementPrinting => 'Hesap özeti kasada yazdırılıyor.';

  @override
  String settingsVersionImbiss(String version) {
    return 'Kassa Imbiss sürüm $version';
  }

  @override
  String settingsVersionGastro(String version) {
    return 'Kassa Gastro sürüm $version';
  }

  @override
  String get stockTitle => 'Stok';

  @override
  String get stockViewStock => 'Mevcut';

  @override
  String get stockViewShopping => 'Alınacaklar';

  @override
  String stockViewShoppingCount(int count) {
    return 'Alınacaklar ($count)';
  }

  @override
  String get stockViewRecipes => 'Tarifler';

  @override
  String get stockNew => 'Yeni stok kalemi';

  @override
  String get stockNewTitle => 'Kalemin adı';

  @override
  String get stockNext => 'İleri';

  @override
  String get stockUnitTitle => 'Birim';

  @override
  String get stockUnitQuestion => 'Bu kalem nasıl sayılır?';

  @override
  String get stockUnitPiece => 'Adet';

  @override
  String get stockUnitPieceHelp => 'Pide, kutu, şişe';

  @override
  String get stockUnitKg => 'Kilogram';

  @override
  String get stockUnitKgHelp => 'Et, salata, pirinç (tarif g olarak)';

  @override
  String get stockUnitLiter => 'Litre';

  @override
  String get stockUnitLiterHelp => 'Sos, yağ (tarif ml olarak)';

  @override
  String get stockSymbolPiece => 'adet';

  @override
  String get stockEmptyTitle => 'Henüz stok kalemi yok';

  @override
  String get stockEmptyBody =>
      'Malzeme ve içecek ekle. Her satış bunları tarife göre düşer.';

  @override
  String get stockStatusEmpty => 'Bitti';

  @override
  String get stockStatusLow => 'Azaldı';

  @override
  String get stockDelivery => 'Teslimat';

  @override
  String get stockCounted => 'Sayıldı';

  @override
  String get stockWaste => 'Atıldı';

  @override
  String get stockEntryDelivery => 'Ne kadar geldi?';

  @override
  String get stockEntryCount => 'Ne kadar var?';

  @override
  String get stockEntryWaste => 'Ne kadar gitti?';

  @override
  String stockCountHelp(String amount) {
    return 'Şu ana kadar: $amount';
  }

  @override
  String get stockMin => 'Asgari stok';

  @override
  String get stockMinHelp =>
      'Stok bunun altına düşerse kalem alışveriş listesine girer.';

  @override
  String get stockTarget => 'Şuna tamamla';

  @override
  String get stockTargetHelp =>
      'Alışverişten sonra bu kadar olmalı. Boşsa asgari stokun iki katı.';

  @override
  String get stockPack => 'Paket';

  @override
  String get stockPackHelp =>
      'Bir kasa veya pakette bu kadar var. Alışveriş listesi tam pakete yuvarlar.';

  @override
  String get stockNotSet => 'Ayarlanmadı';

  @override
  String get stockUnitLocked => 'İlk kayıttan sonra birim değiştirilemez.';

  @override
  String get stockUsedIn => 'Kullanıldığı yerler';

  @override
  String get stockUsedNowhere => 'Henüz hiçbir tarifte yok.';

  @override
  String get stockRemove => 'Kalemi kaldır';

  @override
  String stockRemoved(String name) {
    return '$name kaldırıldı.';
  }

  @override
  String get stockRename => 'Adı değiştir';

  @override
  String stockDeliveredToast(String name, String amount) {
    return '$name: $amount teslim alındı.';
  }

  @override
  String stockCountedToast(String name, String amount) {
    return '$name: $amount sayıldı.';
  }

  @override
  String stockWasteToast(String name, String amount) {
    return '$name: $amount atıldı.';
  }

  @override
  String get stockShoppingEmpty => 'Her şey var.';

  @override
  String get stockShoppingEmptyBody =>
      'Hiçbir şey asgari stokun altında değil.';

  @override
  String stockShoppingStock(String amount) {
    return 'Mevcut $amount';
  }

  @override
  String stockShoppingBuy(String amount) {
    return 'Al: $amount';
  }

  @override
  String get stockShoppingNoAmount => 'Miktar belirle';

  @override
  String get stockDelivered => 'Geldi';

  @override
  String get stockPrint => 'Alışveriş listesini yazdır';

  @override
  String get stockPrinted => 'Alışveriş listesi yazdırıldı.';

  @override
  String get stockRecipeOptions => 'Seçenekler';

  @override
  String get stockRecipeNone => 'Tarif yok';

  @override
  String get stockRecipeNothing => 'Burada bir şey yok';

  @override
  String get stockRecipeNothingBody => 'Ürünleri Ürünler bölümünde eklersin.';

  @override
  String get stockCountSelf => 'Kendini sayar';

  @override
  String get stockCountSelfHelp =>
      'İçecekler için: satılan her adet 1 adet düşer.';

  @override
  String stockCountSelfCategory(int count) {
    return 'Tüm kategori kendini sayar ($count)';
  }

  @override
  String stockCountSelfDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count stok kalemi eklendi.',
    );
    return '$_temp0';
  }

  @override
  String get stockRecipeItemHint => 'Her satışta düşülür.';

  @override
  String get stockRecipeOptionHint => 'Bu seçenek seçildiğinde düşülür.';

  @override
  String get stockAddIngredient => 'Malzeme ekle';

  @override
  String get stockPickTitle => 'Hangi kalem?';

  @override
  String get stockPickEmpty => 'Tüm kalemler zaten tarifte.';

  @override
  String stockEntryRecipe(String name) {
    return '$name porsiyon başına miktar';
  }

  @override
  String stockIngredientRemove(String name) {
    return '$name kaldır';
  }

  @override
  String stockIngredientRemoved(String name) {
    return '$name tariften kaldırıldı.';
  }
}
