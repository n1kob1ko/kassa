// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'l10n.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class L10nZh extends L10n {
  L10nZh([String locale = 'zh']) : super(locale);

  @override
  String get languageSectionTitle => '语言';

  @override
  String get languageSheetTitle => '语言';

  @override
  String get languageChangeLabel => '更改语言';

  @override
  String get loginTitle => '输入 PIN';

  @override
  String get loginHint => '每人都有自己的 PIN';

  @override
  String get loginWrongPin => '此 PIN 不存在。';

  @override
  String get loginFailed => '未成功，请重试。';

  @override
  String loginDigitsEntered(int filled) {
    return '已输入 $filled/4 位';
  }

  @override
  String get shellTabKassa => '收银';

  @override
  String get shellTabBons => '小票记录';

  @override
  String get shellTabOverview => '概览';

  @override
  String get shellTabItems => '商品';

  @override
  String get shellTabClose => '结算';

  @override
  String get shellOffline => '无网络。现金收款照常进行。';

  @override
  String shellSwitchStaff(String name) {
    return '切换员工，当前登录：$name';
  }

  @override
  String get shellSettings => '设置';

  @override
  String get uiUndo => '撤销';

  @override
  String get uiKeypadComma => '逗号';

  @override
  String get uiKeypadDot => '点';

  @override
  String get uiKeypadDelete => '删除最后一位';

  @override
  String get uiReceiptQr => '小票二维码';

  @override
  String get uiListSeparator => '、';

  @override
  String kassaItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件商品',
    );
    return '$_temp0';
  }

  @override
  String kassaCategoryLabel(String name, String items) {
    return '$name，$items';
  }

  @override
  String get kassaFavorites => '常用';

  @override
  String get kassaWithImages => '带图片';

  @override
  String get kassaCompact => '紧凑';

  @override
  String get kassaPlusDeposit => '+ 押金';

  @override
  String get kassaNotForSale => '暂停销售';

  @override
  String kassaOnReceipt(int count) {
    return '小票上 $count 件';
  }

  @override
  String get kassaTagVegan => '纯素';

  @override
  String get kassaTagSpicy => '辣';

  @override
  String kassaOneLess(String name) {
    return '减一份：$name';
  }

  @override
  String kassaOneMore(String name) {
    return '加一份：$name';
  }

  @override
  String get kassaReceipt => '小票';

  @override
  String get kassaClearCart => '清空小票';

  @override
  String get kassaCartCleared => '小票已清空';

  @override
  String get kassaEmptyTitle => '还没有商品';

  @override
  String get kassaEmptyHint => '点击商品，每点一次就加一份到小票。';

  @override
  String get kassaTotal => '合计';

  @override
  String kassaDepositIncluded(String amount) {
    return '含押金 $amount';
  }

  @override
  String kassaTaxIncluded(String amount) {
    return '含增值税 $amount';
  }

  @override
  String get kassaCash => '现金';

  @override
  String get kassaCard => '刷卡';

  @override
  String get kassaCardNotSetUp => '未设置';

  @override
  String get kassaCardLoggedOut => '未登录';

  @override
  String get kassaCardNoInternet => '无网络';

  @override
  String kassaCardFrom(String amount) {
    return '$amount 起';
  }

  @override
  String get kassaCancel => '取消';

  @override
  String get kassaAddToReceipt => '加入小票';

  @override
  String kassaStillToChoose(String groups) {
    return '还需选择：$groups';
  }

  @override
  String get kassaPickOne => '单选';

  @override
  String get kassaAtMostOne => '最多一项';

  @override
  String kassaAtLeast(int min) {
    return '至少 $min 项';
  }

  @override
  String kassaUpTo(int max) {
    return '最多 $max 项';
  }

  @override
  String get kassaPleaseChoose => '请选择';

  @override
  String kassaChosenCount(int count) {
    return '已选 $count 项';
  }

  @override
  String kassaOptionChosen(String name) {
    return '$name，已选';
  }

  @override
  String get kassaPayCashTitle => '现金付款';

  @override
  String get kassaBackToReceipt => '返回小票';

  @override
  String get kassaAmountDue => '应付';

  @override
  String get kassaGiven => '实收';

  @override
  String get kassaExact => '正好';

  @override
  String get kassaOtherAmount => '其他金额';

  @override
  String get kassaShowSuggestions => '显示建议金额';

  @override
  String get kassaStillMissing => '还差';

  @override
  String get kassaChange => '找零';

  @override
  String get kassaSaveFailed => '小票未能保存，请重试。';

  @override
  String get kassaFinish => '完成';

  @override
  String get kassaFinishAndPrint => '完成并打印小票';

  @override
  String get kassaWaitingForCard => '等待刷卡';

  @override
  String get kassaCardHint => '请顾客将卡或手机靠近读卡器。';

  @override
  String get kassaPaid => '已付款';

  @override
  String kassaReceiptNumber(int number) {
    return '小票号 $number';
  }

  @override
  String get kassaPaidExact => '金额正好';

  @override
  String get kassaGiveChange => '请找零';

  @override
  String get kassaGiveChangeFromDrawer => '请从钱箱找零';

  @override
  String get kassaPaidByCard => '已刷卡付款';

  @override
  String get kassaNextCustomer => '下一位顾客';

  @override
  String get kassaPrinting => '正在打印小票…';

  @override
  String get kassaPrinted => '小票已打印';

  @override
  String get kassaPrintAgain => '重新打印';

  @override
  String get cardAlreadyRunning => '已有一笔刷卡付款正在进行。';

  @override
  String get cardEmptyReceipt => '小票是空的。';

  @override
  String cardMinimum(String amount) {
    return '刷卡最低金额为 $amount。';
  }

  @override
  String get cardNotStarted => '无法开始刷卡付款。';

  @override
  String get cardDeclined => '刷卡付款未完成。';

  @override
  String get cardCancelled => '刷卡付款已取消。';

  @override
  String get cardNoInternet => '无网络，暂时无法刷卡。';

  @override
  String get cardNotLoggedIn => 'SumUp 未登录，请在设置中登录。';

  @override
  String get cardNoReader => '未连接读卡器，请在设置中连接。';

  @override
  String get cardPermission => 'Kassa 需要蓝牙和位置权限。';

  @override
  String get cardFailed => '刷卡付款失败。';

  @override
  String cardFailedDetail(String detail) {
    return '刷卡付款失败。（$detail）';
  }

  @override
  String get printNotSetUp => '未设置小票打印机。';

  @override
  String get printUnreachable => '打印机未就绪。是否已开机并连接？';

  @override
  String get printNoPermission => 'Kassa 无权使用打印机，请授予权限。';

  @override
  String get printPaperOut => '打印机未就绪。纸已用完。';

  @override
  String get printCoverOpen => '打印机未就绪。机盖未关。';

  @override
  String get printTimeout => '打印机未就绪。没有响应。';

  @override
  String outageTitle(String since) {
    return '签名自 $since 起中断';
  }

  @override
  String get outageSellOn => '可以照常继续销售。';

  @override
  String get outageKeepsWorking => 'Kassa 照常运行。请告知店长。';

  @override
  String get outageRejected => 'A-Trust 拒绝了登录信息。请叫店长来。';

  @override
  String get outageNotYet => '仍未恢复。';

  @override
  String get outageBack => '签名已恢复。';

  @override
  String get outageRetry => '重新检查';

  @override
  String get outageRepin => '重新输入 PIN';

  @override
  String get unclearTitle => '这笔刷卡付款成功了吗？';

  @override
  String unclearStarted(String time, String name) {
    return '$name 于 $time 发起';
  }

  @override
  String unclearMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '还有 $count 项',
    );
    return '$_temp0';
  }

  @override
  String unclearNoAnswer(String amount, String time) {
    return 'Kassa 没有收到 SumUp 的回复。请在 SumUp 应用的“销售”中查看 $time 的 $amount 是否已到账。';
  }

  @override
  String get unclearUnreadable =>
      '菜单已更改，小票无法再重建。请选择“否”。如果款项已到 SumUp，请在 SumUp 应用中退款并重新收款。';

  @override
  String get unclearFailed => '未成功，请重试。';

  @override
  String get unclearYes => '是，已到账';

  @override
  String get unclearNo => '否，未到账';

  @override
  String get unclearEffectPaidPrint => 'Kassa 将小票记为刷卡付款并打印。';

  @override
  String get unclearEffectPaid => 'Kassa 将小票记为刷卡付款。';

  @override
  String get unclearEffectRestore => 'Kassa 放弃这笔付款，并把商品放回小票。';

  @override
  String get unclearEffectDiscard => 'Kassa 放弃这笔付款。当前小票保持不变。';

  @override
  String get unclearConfirm => '确认';

  @override
  String get unclearBack => '返回';

  @override
  String get dateMonthJanuary => '1月';

  @override
  String get dateMonthFebruary => '2月';

  @override
  String get dateMonthMarch => '3月';

  @override
  String get dateMonthApril => '4月';

  @override
  String get dateMonthMay => '5月';

  @override
  String get dateMonthJune => '6月';

  @override
  String get dateMonthJuly => '7月';

  @override
  String get dateMonthAugust => '8月';

  @override
  String get dateMonthSeptember => '9月';

  @override
  String get dateMonthOctober => '10月';

  @override
  String get dateMonthNovember => '11月';

  @override
  String get dateMonthDecember => '12月';

  @override
  String get dateWeekdayMonday => '星期一';

  @override
  String get dateWeekdayTuesday => '星期二';

  @override
  String get dateWeekdayWednesday => '星期三';

  @override
  String get dateWeekdayThursday => '星期四';

  @override
  String get dateWeekdayFriday => '星期五';

  @override
  String get dateWeekdaySaturday => '星期六';

  @override
  String get dateWeekdaySunday => '星期日';

  @override
  String get dateWeekdayShortMonday => '周一';

  @override
  String get dateWeekdayShortTuesday => '周二';

  @override
  String get dateWeekdayShortWednesday => '周三';

  @override
  String get dateWeekdayShortThursday => '周四';

  @override
  String get dateWeekdayShortFriday => '周五';

  @override
  String get dateWeekdayShortSaturday => '周六';

  @override
  String get dateWeekdayShortSunday => '周日';

  @override
  String dateWeekdayDayMonth(String weekday, int day, String month) {
    return '$month$day日 $weekday';
  }

  @override
  String get bonsTitle => '小票记录';

  @override
  String bonsToday(String day) {
    return '今天，$day';
  }

  @override
  String bonsDayLabel(String weekday, int day, String month) {
    return '$month$day日 $weekday';
  }

  @override
  String get bonsChooseDay => '选择日期';

  @override
  String get bonsNoneThatDay => '这一天没有小票。';

  @override
  String get bonsNoneToday => '今天还没有小票。';

  @override
  String get bonsNoneForFilter => '没有符合此筛选的小票。';

  @override
  String get bonsFilterAll => '全部';

  @override
  String get bonsCash => '现金';

  @override
  String get bonsCard => '刷卡';

  @override
  String get bonsCashAndCard => '现金 + 刷卡';

  @override
  String get bonsVoided => '已作废';

  @override
  String get bonsVoidReceipt => '作废单';

  @override
  String get bonsKindStart => '启用小票';

  @override
  String get bonsKindMonth => '月度小票';

  @override
  String get bonsKindYear => '年度小票';

  @override
  String get bonsKindZero => '零元小票';

  @override
  String get bonsKindCollective => '汇总小票';

  @override
  String get bonsKindClosing => '终止小票';

  @override
  String bonsNumberShort(int number) {
    return '$number 号';
  }

  @override
  String get bonsPrint => '打印';

  @override
  String get bonsVoid => '作废';

  @override
  String get bonsNothingSelected => '点按一张小票即可查看。';

  @override
  String bonsTime(String time) {
    return '$time';
  }

  @override
  String get bonsDeposit => '押金';

  @override
  String bonsTaxRate(int percent) {
    return '增值税 $percent %';
  }

  @override
  String get bonsPayment => '付款方式';

  @override
  String bonsVoidOf(String number) {
    return '作废 $number 号小票';
  }

  @override
  String bonsVoidedBy(String name) {
    return '作废人：$name';
  }

  @override
  String bonsCreatedBy(String name) {
    return '创建人：$name';
  }

  @override
  String bonsRungUpBy(String name) {
    return '收银员：$name';
  }

  @override
  String get bonsVoidedNotCounted => '已作废。此小票不计入营业额。';

  @override
  String bonsVoidedByNotCounted(String name) {
    return '由 $name 作废。此小票不计入营业额。';
  }

  @override
  String bonsCashBoxId(String id) {
    return '收银机编号 $id';
  }

  @override
  String get bonsTestReceipt => '测试小票';

  @override
  String get bonsDeviceFailed => '安全装置故障';

  @override
  String get bonsOutageTitle => '安全装置故障期间';

  @override
  String bonsOutageStart(String number, String time) {
    return '开始：$number 号小票，$time';
  }

  @override
  String bonsOutageEnd(String number, String time) {
    return '结束：$number 号小票，$time';
  }

  @override
  String bonsOutageCount(String count) {
    return '无签名小票：$count';
  }

  @override
  String get bonsProbeSignature => '带试用签名的测试小票。';

  @override
  String get bonsQrOnPaper => '打印的小票上也有二维码。';

  @override
  String get bonsVoidFailed => '作废未能保存。请重试。';

  @override
  String get bonsVoidOlderThanProbe => '此小票早于试用签名，无法作废。';

  @override
  String get bonsVoidFromTestTime => '此小票来自测试期，无法作废。';

  @override
  String bonsVoidQuestion(int number) {
    return '确定作废小票号 $number？';
  }

  @override
  String bonsVoidCashBack(String amount) {
    return '请退还现金 $amount。';
  }

  @override
  String get bonsVoidCardHint => '款项不会自动退回。请在 SumUp 应用中退款。';

  @override
  String get bonsVoidConfirmCard => '作废，我会在 SumUp 中退款';

  @override
  String get bonsVoidConfirm => '确定作废';

  @override
  String get itemsTitle => '商品';

  @override
  String get itemsWithChoice => '含选项';

  @override
  String itemsPlusDeposit(String amount) {
    return '另加押金 $amount';
  }

  @override
  String get itemsColumnItem => '商品';

  @override
  String get itemsPrice => '价格';

  @override
  String get itemsFavorite => '收藏';

  @override
  String get itemsInSale => '在售';

  @override
  String itemsFavoriteRemove(String name) {
    return '将 $name 移出收藏';
  }

  @override
  String itemsFavoriteAdd(String name) {
    return '将 $name 加入收藏';
  }

  @override
  String itemsInSaleLabel(String name) {
    return '$name 在售';
  }

  @override
  String get itemsChangePrice => '修改价格';

  @override
  String itemsDepositToggle(String amount) {
    return '押金 $amount';
  }

  @override
  String get itemsVegan => '纯素';

  @override
  String get itemsSpicy => '辣';

  @override
  String get itemsTaxRate => '税率';

  @override
  String get itemsChoiceWhenRinging => '点单时的选项';

  @override
  String itemsChoiceGroups(String groups) {
    return '$groups。';
  }

  @override
  String get itemsWriteFailed => '未成功，请重试。';

  @override
  String itemsNewPrice(String amount) {
    return '新价格，原价 $amount';
  }

  @override
  String get itemsApply => '确定';

  @override
  String get itemsNewItem => '新商品';

  @override
  String get itemsNewCategory => '分类';

  @override
  String get itemsEditCategory => '编辑分类';

  @override
  String get itemsName => '名称';

  @override
  String get itemsSave => '保存';

  @override
  String get itemsCreate => '添加';

  @override
  String get itemsNext => '下一步';

  @override
  String get itemsChangeName => '修改名称';

  @override
  String get itemsCategory => '分类';

  @override
  String get itemsRemove => '移除商品';

  @override
  String itemsRemoved(String name) {
    return '已移除$name';
  }

  @override
  String itemsRemovedList(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已移除的商品（$count）',
    );
    return '$_temp0';
  }

  @override
  String get itemsRestore => '恢复';

  @override
  String get itemsMoveTitle => '移到哪个分类？';

  @override
  String get categorySheetNewTitle => '新分类';

  @override
  String get categorySheetEditTitle => '编辑分类';

  @override
  String get categoryTicketTo => '出单到';

  @override
  String get categoryTicketToHint => '仅适用于这台收银机。也可在设置的“厨房”中修改。';

  @override
  String get categoryRemove => '移除分类';

  @override
  String categoryRemoveBlocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '其中还有 $count 个商品。分类清空后才能移除。',
    );
    return '$_temp0';
  }

  @override
  String categoryRemoved(String name) {
    return '已移除$name';
  }

  @override
  String get overviewTitle => '概览';

  @override
  String get overviewRangeToday => '今天';

  @override
  String get overviewRange7 => '7 天';

  @override
  String get overviewRange30 => '30 天';

  @override
  String get overviewLast7 => '最近 7 天';

  @override
  String get overviewLast30 => '最近 30 天';

  @override
  String overviewHourRange(int from, int to) {
    return '$from:00–$to:00';
  }

  @override
  String overviewSameAsWeekday(String weekday) {
    return '与上$weekday持平';
  }

  @override
  String overviewMoreThanWeekday(int percent, String weekday) {
    return '比上$weekday多 $percent %';
  }

  @override
  String overviewLessThanWeekday(int percent, String weekday) {
    return '比上$weekday少 $percent %';
  }

  @override
  String overviewSameAsDaysBefore(int days) {
    return '与前 $days 天持平';
  }

  @override
  String overviewMoreThanDaysBefore(int percent, int days) {
    return '比前 $days 天多 $percent %';
  }

  @override
  String overviewLessThanDaysBefore(int percent, int days) {
    return '比前 $days 天少 $percent %';
  }

  @override
  String get overviewRevenue => '营业额';

  @override
  String get overviewReceipts => '小票';

  @override
  String get overviewPerReceipt => '每张小票';

  @override
  String get overviewVoids => '作废';

  @override
  String get overviewPerHour => '每小时营业额';

  @override
  String get overviewPerDay => '每日营业额';

  @override
  String get overviewNoneInRange => '此期间还没有小票。';

  @override
  String overviewBarLabel(String label, String amount) {
    return '$label，$amount';
  }

  @override
  String get overviewLoadFailed => '无法加载数据。';

  @override
  String get overviewRetry => '重试';

  @override
  String get overviewPayments => '付款方式';

  @override
  String get overviewNoReceipts => '还没有小票。';

  @override
  String get overviewTopItems => '畅销商品';

  @override
  String get overviewByCategory => '按分类';

  @override
  String closeClockTime(String time) {
    return '$time';
  }

  @override
  String closeBonCount(int count, String formatted) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$formatted 张小票',
    );
    return '$_temp0';
  }

  @override
  String get closeReasonBank => '银行';

  @override
  String get closeReasonPurchase => '采购';

  @override
  String get closeReasonChange => '备用零钱';

  @override
  String get closeReasonOther => '其他';

  @override
  String get closeCashIn => '存入现金';

  @override
  String get closeCashOut => '取出现金';

  @override
  String get closeCloseSheet => '关闭';

  @override
  String get closeAmount => '金额';

  @override
  String get closeReason => '原因';

  @override
  String get closeSaveCashIn => '确认存入';

  @override
  String get closeSaveCashOut => '确认取出';

  @override
  String get closeFloatTitle => '备用零钱';

  @override
  String get closeFloatQuestionDrawer => '今早钱箱里有多少备用零钱？';

  @override
  String get closeFloatQuestion => '今早有多少备用零钱？';

  @override
  String get closeSaveFloat => '保存备用零钱';

  @override
  String get closeNothingTyped => '尚未输入';

  @override
  String get closeExact => '完全一致';

  @override
  String get closeMissing => '短缺';

  @override
  String get closeTooMuchDrawer => '钱箱多出';

  @override
  String get closeTooMuchCash => '现金多出';

  @override
  String get closeCountDrawer => '清点钱箱';

  @override
  String get closeCountCash => '清点现金';

  @override
  String closeStep(int step, int total) {
    return '第 $step 步，共 $total 步';
  }

  @override
  String get closeExpectedDrawer => '钱箱应有';

  @override
  String get closeExpectedCash => '现金应有';

  @override
  String get closeCounted => '清点金额';

  @override
  String get closeNext => '下一步';

  @override
  String get closeLeaveInDrawer => '留在钱箱';

  @override
  String get closeFloatForTomorrow => '明天的备用零钱';

  @override
  String get closeDifferenceToExpected => '与应有差额';

  @override
  String get closeLeaveQuestionDrawer => '留多少备用零钱在钱箱里？';

  @override
  String get closeLeaveQuestion => '留多少备用零钱？';

  @override
  String get closeMoreThanCounted => '留存金额不能超过清点金额。';

  @override
  String get closeYouTakeOut => '取出';

  @override
  String get closeBack => '返回';

  @override
  String get closeCloseDay => '完成日结';

  @override
  String get closeDayClosed => '已日结';

  @override
  String get closeDayIsClosed => '今日已完成日结。';

  @override
  String get closeNoOpenDay => '没有未结的营业日。';

  @override
  String get closeNextDayStarts => '下一个营业日从第一张小票开始。';

  @override
  String closeTakenOut(String amount) {
    return '已取出：$amount';
  }

  @override
  String closeTomorrowDrawer(String amount) {
    return '明天钱箱里有 $amount 备用零钱。';
  }

  @override
  String closeTomorrow(String amount) {
    return '明天有 $amount 备用零钱。';
  }

  @override
  String closeClosedBy(String name, String time) {
    return '$name 于 $time 完成日结';
  }

  @override
  String get closePrintReport => '打印报表';

  @override
  String get closeToKassa => '返回收银';

  @override
  String get closeReportPrinted => '报表已打印。';

  @override
  String get closeTitle => '日结';

  @override
  String get closeDay => '日';

  @override
  String get closeMonth => '月';

  @override
  String get closePastDays => '往日';

  @override
  String get closePastDaysNone => '还没有已日结的日子。';

  @override
  String get closePastDaysMore => '显示更早的日子';

  @override
  String get closeClosedPill => '已日结';

  @override
  String get closeLoadFailed => '未成功，请重新打开此页面。';

  @override
  String get closeDrawer => '钱箱';

  @override
  String get closeCash => '现金';

  @override
  String get closeFloatMorning => '今早备用零钱';

  @override
  String get closeStillOpen => '待定';

  @override
  String get closeCashTakings => '现金收入';

  @override
  String closeDeposited(String reason) {
    return '存入：$reason';
  }

  @override
  String closeWithdrawn(String reason) {
    return '取出：$reason';
  }

  @override
  String get closeDifference => '差额';

  @override
  String get closeIncome => '收入';

  @override
  String get closeTotal => '合计';

  @override
  String get closeTax => '税';

  @override
  String get closeRevenue => '营业额';

  @override
  String get closeOfWhichVat => '其中增值税';

  @override
  String closeVatRate(int percent) {
    return '增值税 $percent %';
  }

  @override
  String get closeDepositNoVat => '押金，不含增值税';

  @override
  String get closeForgotten => '上一个营业日尚未日结。';

  @override
  String get closeNow => '立即日结';

  @override
  String get dateMonthShortJanuary => '1月';

  @override
  String get dateMonthShortFebruary => '2月';

  @override
  String get dateMonthShortMarch => '3月';

  @override
  String get dateMonthShortApril => '4月';

  @override
  String get dateMonthShortMay => '5月';

  @override
  String get dateMonthShortJune => '6月';

  @override
  String get dateMonthShortJuly => '7月';

  @override
  String get dateMonthShortAugust => '8月';

  @override
  String get dateMonthShortSeptember => '9月';

  @override
  String get dateMonthShortOctober => '10月';

  @override
  String get dateMonthShortNovember => '11月';

  @override
  String get dateMonthShortDecember => '12月';

  @override
  String closeMonthYear(String month, int year) {
    return '$year年$month';
  }

  @override
  String closePeriodSameYear(String from, String to, int year) {
    return '$year年$from至$to';
  }

  @override
  String closePeriodTwoYears(String from, String to) {
    return '$from至$to';
  }

  @override
  String closePeriodDates(String from, String to) {
    return '$from 至 $to';
  }

  @override
  String get closeMonthlyReport => '月度结算';

  @override
  String get closeReport => '结算';

  @override
  String get closePeriod => '期间';

  @override
  String closeFirstMonthlyReport(String date) {
    return '首份月度结算从 $date 起可用。';
  }

  @override
  String closeDayMonth(int day, String month) {
    return '$month$day日';
  }

  @override
  String get closeNoReceiptsInPeriod => '此期间没有小票。';

  @override
  String get closeRangeHint => '先点按第一个月，再点按最后一个月。';

  @override
  String closeMonthAvailableHint(String month, String date) {
    return '$month在月底结束后、自 $date 起可用。';
  }

  @override
  String get closeTestMode => '测试模式';

  @override
  String get closePeriodPrinted => '结算已打印。';

  @override
  String get closeSignatureYear => '签名年度小票';

  @override
  String get closeSignatureMonth => '签名月度小票';

  @override
  String get closeSignatureComes => '将随下一张小票自动生成。';

  @override
  String closeSignatureCreated(String date, String time, int number) {
    return '创建于 $date $time，小票号 $number';
  }

  @override
  String get closePrint => '打印';

  @override
  String get closeDays => '天';

  @override
  String get closeMonths => '月份';

  @override
  String get closeScreenOnly => '仅在屏幕上显示，不打印';

  @override
  String get closeAlsoOnPaper => '也会打印在纸上';

  @override
  String get closeOneMonth => '单月';

  @override
  String get closeFromTo => '起止';

  @override
  String get closeYearBefore => '上一年';

  @override
  String get closeYearAfter => '下一年';

  @override
  String get closeNoPrinter => '未设置打印机。';

  @override
  String get settingsTitle => '设置';

  @override
  String settingsRegisterAt(String business) {
    return '$business 的 Kassa 1';
  }

  @override
  String get settingsDevices => '本收银机的设备';

  @override
  String get settingsDrawer => '钱箱';

  @override
  String get settingsDrawerHelp => '如果没有钱箱，请关闭。';

  @override
  String get settingsDeviceTest => '测试设备';

  @override
  String get settingsDeviceTestHelp => '测试打印、打开钱箱。';

  @override
  String get settingsDisplay => '显示';

  @override
  String get settingsImages => '商品带图片';

  @override
  String get settingsImagesHelp => '带照片的大按钮。';

  @override
  String get settingsView => '外观';

  @override
  String get settingsViewHelp => '晚上和光线暗的地方用深色更舒适。';

  @override
  String get settingsThemeSystem => '跟随平板';

  @override
  String get settingsThemeLight => '浅色';

  @override
  String get settingsThemeDark => '深色';

  @override
  String get settingsRegister => '收银';

  @override
  String get settingsVoidChef => '仅店长可作废';

  @override
  String get settingsVoidChefHelp => '员工将无法作废小票。';

  @override
  String get settingsPayments => '付款';

  @override
  String get settingsSplitPayment => '部分现金，其余刷卡';

  @override
  String get settingsCardTip => '刷卡时收小费';

  @override
  String get settingsDiscount => '折扣';

  @override
  String get settingsOpenAmount => '自定义金额';

  @override
  String get settingsAccessOff => '关闭';

  @override
  String get settingsAccessAll => '所有人';

  @override
  String get settingsAccessChef => '仅店长';

  @override
  String get settingsKind => '收银方式';

  @override
  String get settingsKindImbiss => '快餐';

  @override
  String get settingsKindImbissHelp => '点单后立即收款';

  @override
  String get settingsKindRestaurant => '餐厅';

  @override
  String get settingsKindRestaurantHelp => '桌台和未结订单';

  @override
  String settingsKindBlocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '有 $count 个订单未结。请先结账或取消。',
    );
    return '$_temp0';
  }

  @override
  String get settingsKindPlanLocked => '餐厅是单独的套餐。请联系您的服务商。';

  @override
  String settingsKindPlanPending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '您的套餐是快餐。$count 个未结订单结账或取消后，收银将切换为快餐。',
    );
    return '$_temp0';
  }

  @override
  String get settingsKindPlanRestaurant => '您的套餐是餐厅。您可以将单个收银设为快餐，例如自取柜台。';

  @override
  String get settingsTables => '桌台';

  @override
  String get settingsTableCount => '桌台数量';

  @override
  String get settingsOrderCancel => '取消已点菜品';

  @override
  String get settingsDepositReturn => '退押金';

  @override
  String get settingsVoucher => '礼券';

  @override
  String get settingsVoucherInfo => '出售和兑换礼券';

  @override
  String get settingsInvoice => '企业发票';

  @override
  String get settingsInvoiceInfo => '打印带有顾客名称和地址的小票';

  @override
  String get settingsReceiptTitle => '顾客小票';

  @override
  String get settingsReceiptAlways => '始终打印';

  @override
  String get settingsReceiptAlwaysInfo => '每笔销售后打印，和以前一样';

  @override
  String get settingsReceiptBoth => '打印和电子';

  @override
  String get settingsReceiptBothInfo => '打印并同时显示二维码';

  @override
  String get settingsReceiptDigital => '电子，按需打印';

  @override
  String get settingsReceiptDigitalInfo => '显示二维码，点按才打印';

  @override
  String get settingsReceiptNeedsServer => '仅在 Kassa 已连接服务器时可用。';

  @override
  String get settingsReceiptQrHint => '顾客必须能看到屏幕上的二维码。';

  @override
  String settingsVersion(String version) {
    return 'Kassa 版本 $version';
  }

  @override
  String get kitchenTitle => '厨房';

  @override
  String get kitchenVoided => '作废';

  @override
  String get kitchenCopy => '副本';

  @override
  String get kitchenSample => '测试';

  @override
  String kitchenTable(int number) {
    return '桌 $number';
  }

  @override
  String kitchenCounter(int number) {
    return '柜台 $number';
  }

  @override
  String kitchenMovedTo(String from, String to) {
    return '$from 现在是 $to';
  }

  @override
  String get settingsKitchen => '厨房';

  @override
  String get settingsKitchenMode => '厨房单';

  @override
  String get settingsKitchenOff => '关闭';

  @override
  String get settingsKitchenAtReceiptPrinter => '在小票打印机';

  @override
  String get settingsKitchenAtKitchenPrinter => '在厨房打印机';

  @override
  String get settingsKitchenLanguage => '厨房单语言';

  @override
  String get settingsKitchenNoPrinter => '未设置厨房打印机。不会打印厨房单。';

  @override
  String get settingsKitchenCategories => '发送到厨房的分类';

  @override
  String get settingsKitchenCategoryOn => '打印在厨房单上';

  @override
  String get settingsKitchenCategoryOff => '不打印在厨房单上';

  @override
  String get settingsKitchenPreview => '预览';

  @override
  String get settingsKitchenSample => '打印样张';

  @override
  String get settingsKitchenSamplePrinting => '正在打印…';

  @override
  String get settingsKitchenSamplePrinted => '样张已打印。';

  @override
  String get kassaKitchenNotPrinted => '厨房单未打印';

  @override
  String get kassaKitchenPrint => '打印厨房单';

  @override
  String get kassaKitchenPrinting => '正在打印厨房单…';

  @override
  String get kassaKitchenPrinted => '厨房单已打印。';

  @override
  String get bonsKitchenNothing => '这张小票上没有需要厨房制作的内容。';

  @override
  String get settingsKitchenNoReceiptPrinter => '未设置小票打印机。不会打印厨房单。';

  @override
  String kassaKitchenLateMore(int count) {
    return '其他未打印的厨房单：$count';
  }

  @override
  String get kassaKitchenDismiss => '隐藏';

  @override
  String get tipGuestPays => '顾客支付';

  @override
  String get tipTip => '小费';

  @override
  String get tipNone => '不加小费';

  @override
  String tipToTerminal(String amount) {
    return '去终端收款 $amount';
  }

  @override
  String tipConfirm(String amount) {
    return '小费 $amount？';
  }

  @override
  String get tipConfirmYes => '是的，没错';

  @override
  String get tipConfirmNo => '修改';

  @override
  String get tipTooLow => '金额小于应付总额。';

  @override
  String kassaTipDone(String amount) {
    return '其中小费 $amount';
  }

  @override
  String unclearTip(String amount) {
    return '其中小费 $amount';
  }

  @override
  String get closeReasonTip => '小费';

  @override
  String get splitWhole => '全额';

  @override
  String get splitPart => '部分现金';

  @override
  String get splitCashPart => '现金部分';

  @override
  String get splitRest => '其余刷卡';

  @override
  String splitGo(String amount) {
    return '继续刷卡 $amount';
  }

  @override
  String get splitNeedCash => '请输入现金部分。';

  @override
  String splitRestTooSmall(String amount) {
    return '刷卡部分至少 $amount。';
  }

  @override
  String splitCardFailed(String amount) {
    return '刷卡未付款。请退还现金 $amount 或再试一次。';
  }

  @override
  String kassaCashPartDone(String amount) {
    return '现金部分 $amount';
  }

  @override
  String unclearCashPart(String amount) {
    return '现金部分 $amount 已收取。';
  }

  @override
  String unclearReturnCash(String amount) {
    return '请退还现金 $amount。';
  }

  @override
  String bonsVoidMixedCash(String amount) {
    return '请退还现金 $amount。';
  }

  @override
  String bonsVoidCardBack(String amount) {
    return '请在 SumUp 中退款 $amount。';
  }

  @override
  String bonsVoidCardBackTip(String amount, String tip) {
    return '请在 SumUp 中退款 $amount，其中小费 $tip。';
  }

  @override
  String bonsVoidCashIn(String amount) {
    return '你收回现金 $amount。';
  }

  @override
  String bonsVoidVoucherBack(String code, String amount) {
    return '礼券 $code 退回 $amount。';
  }

  @override
  String bonsVoidVoucherSold(String code) {
    return '此后礼券 $code 失效。请收回礼券凭条。';
  }

  @override
  String get discountTitle => '折扣';

  @override
  String discountOn(String what) {
    return '折扣对象：$what';
  }

  @override
  String get discountWholeReceipt => '整张小票';

  @override
  String get discountReason => '原因';

  @override
  String get discountReasonRegular => '常客';

  @override
  String get discountReasonStaff => '员工';

  @override
  String get discountReasonComplaint => '投诉';

  @override
  String get discountReasonPromotion => '促销';

  @override
  String get discountReasonInvitation => '请客';

  @override
  String get discountHeight => '幅度';

  @override
  String get discountAmount => '金额';

  @override
  String get discountNew => '新价';

  @override
  String get discountRemove => '移除';

  @override
  String get discountApply => '应用';

  @override
  String get discountLineHint => '只给一行打折：点小票上的那一行。';

  @override
  String discountRowPercent(int percent, String reason) {
    return '−$percent % $reason';
  }

  @override
  String discountRowAmount(String reason) {
    return '折扣 $reason';
  }

  @override
  String get openAmountTitle => '自定义金额';

  @override
  String get openAmountAmount => '金额';

  @override
  String get openAmountTax => '税率';

  @override
  String get openAmountAdd => '加入小票';

  @override
  String get openAmountNeedTax => '请选择税率';

  @override
  String openAmountLine(int percent) {
    return '杂项 $percent %';
  }

  @override
  String get closeDiscounts => '折扣';

  @override
  String get closeCardTip => '刷卡小费';

  @override
  String get closeCardAccount => '入卡账户';

  @override
  String get bonsSubtotal => '小计';

  @override
  String get bonsTipIncluded => '其中小费';

  @override
  String get kassaMore => '更多';

  @override
  String get kassaDepositReturn => '退押金';

  @override
  String get depositReturnTotal => '退还';

  @override
  String get depositReturnAdd => '加入小票';

  @override
  String kassaPayOut(String amount) {
    return '现金退付 $amount';
  }

  @override
  String get kassaDepositReturnDenied => '你没有退押金的权限。';

  @override
  String get kassaPayOutDone => '需退付';

  @override
  String get kassaVoucher => '礼券';

  @override
  String get voucherSell => '出售';

  @override
  String get voucherCheck => '查询';

  @override
  String get voucherOther => '其他金额';

  @override
  String get voucherAdd => '加入小票';

  @override
  String voucherRange(String min, String max) {
    return '$min 至 $max';
  }

  @override
  String get voucherNotWithRedeem => '此小票正在用礼券支付。';

  @override
  String get voucherCode => '券码';

  @override
  String get voucherValue => '面值';

  @override
  String get voucherBalance => '余额';

  @override
  String get voucherUnknown => '收银系统里没有这张礼券。';

  @override
  String get voucherReadFailed => '未成功，请重试。';

  @override
  String get voucherStateActive => '有效';

  @override
  String get voucherStateEmpty => '已用完';

  @override
  String get voucherStateVoided => '已作废';

  @override
  String get voucherStateOverdrawn => '已透支';

  @override
  String get voucherIsTest => '测试礼券';

  @override
  String get voucherMoveSale => '售出';

  @override
  String get voucherMoveRedeem => '已使用';

  @override
  String get voucherMoveVoidSale => '销售已作废';

  @override
  String get voucherMoveVoidRedeem => '使用已作废';

  @override
  String get voucherMoveOther => '其他记录';

  @override
  String get voucherPrint => '打印礼券';

  @override
  String get bonsVoidVoucherRedeemed => '礼券已被使用，此小票无法作废。';

  @override
  String get bonsVoucherPrinted => '礼券已打印';

  @override
  String get kassaPayVoucher => '礼券';

  @override
  String get voucherRedeemTitle => '使用礼券';

  @override
  String get voucherDue => '应付';

  @override
  String get voucherUse => '本次使用';

  @override
  String get voucherLeft => '礼券剩余';

  @override
  String voucherRedeemAll(String amount) {
    return '使用 $amount';
  }

  @override
  String voucherRedeemPart(String amount, String rest) {
    return '使用 $amount，还需支付 $rest';
  }

  @override
  String get voucherEmpty => '这张礼券已用完。';

  @override
  String get voucherVoided => '这张礼券已作废。';

  @override
  String get voucherTestOnly => '这是一张测试礼券。';

  @override
  String get voucherLiveOnly => '这张礼券在测试模式下无效。';

  @override
  String get voucherAlreadyOnReceipt => '这张礼券已在小票上。';

  @override
  String get kassaDue => '还需支付';

  @override
  String get kassaFinishVoucher => '用礼券结账';

  @override
  String get kassaPaidByVoucher => '已用礼券支付';

  @override
  String get voucherChanged => '余额已变动，请再看一遍。';

  @override
  String unclearVoucherPart(String amount) {
    return '礼券支付 $amount';
  }

  @override
  String voucherWithCode(String code) {
    return '礼券 $code';
  }

  @override
  String get invoiceButton => '企业发票';

  @override
  String get invoiceRecipient => '发票抬头';

  @override
  String get invoicePrint => '打印发票';

  @override
  String get invoiceChange => '修改';

  @override
  String get invoicePrinted => '发票已打印。';

  @override
  String get invoiceHint400 => '超过 400 €：发票需要客户的名称和地址。';

  @override
  String get customerPickerTitle => '选择企业客户';

  @override
  String get customerAll => '全部';

  @override
  String get customerNew => '新客户';

  @override
  String get customerEmpty => '还没有保存的企业客户。';

  @override
  String get customerFormTitle => '发票收件人';

  @override
  String get customerName => '公司名称';

  @override
  String get customerAddress1 => '街道和门牌号';

  @override
  String get customerAddress2 => '邮编和城市';

  @override
  String get customerVatId => '增值税号（如有）';

  @override
  String get customerKeep => '保存为企业客户';

  @override
  String get customerSave => '确定';

  @override
  String get customerCancel => '取消';

  @override
  String get customerSaveFailed => '未成功，请重试。';

  @override
  String get customerNameMissing => '请输入名称。';

  @override
  String get customerAddressMissing => '请输入地址。';

  @override
  String get customerVatIdMissing => '超过 10,000 € 时，发票需要客户的增值税号。';

  @override
  String get customerTooLong => '文字太长。';

  @override
  String get kassaReceiptQrCaption => '用手机领取小票';

  @override
  String get kassaPrintReceiptNow => '打印小票';

  @override
  String get kassaReceiptOfflinePrinted => '没有网络，正在打印小票。';

  @override
  String get kassaReceiptOfflineLater => '没有网络：电子小票稍后才能查看。';

  @override
  String get bonsDeliveryTitle => '小票';

  @override
  String get bonsDeliveryPrinted => '已打印';

  @override
  String get bonsDeliveryDigital => '已提供电子版';

  @override
  String get closeVoucherPaid => '礼券支付';

  @override
  String get closeVoucherSold => '已售礼券';

  @override
  String get closeDepositReturn => '退押金';

  @override
  String get closeTaxVouchers => '其中礼券';

  @override
  String get bonsPaymentVoucher => '礼券';

  @override
  String get bonsFilterVoucher => '礼券';

  @override
  String get bonsCashPaidOut => '现金支出';

  @override
  String get bonsVoucherLeft => '剩余余额';

  @override
  String get tablesInstantSale => '直接收款';

  @override
  String get tablesNewCounterOrder => '新柜台订单';

  @override
  String tablesTable(int number) {
    return '桌 $number';
  }

  @override
  String tablesCounter(int number) {
    return '柜台 $number';
  }

  @override
  String tablesSince(String time) {
    return '$time 起';
  }

  @override
  String get tablesNotOrdered => '未下单';

  @override
  String get tablesKitchenMissing => '厨房单未打印';

  @override
  String tablesHandheldReceiptMissing(int number, String name) {
    return '手持设备收款的$name小票 $number 未打印。';
  }

  @override
  String tablesHandheldReceiptMissingPlain(int number) {
    return '手持设备收款的小票 $number 未打印。';
  }

  @override
  String get tablesInterim => '预结单';

  @override
  String get tablesCardPending => '刷卡付款未完成';

  @override
  String get tablesBackToTables => '桌台';

  @override
  String get closeOrders => '订单';

  @override
  String get closeOpenOrders => '未结订单';

  @override
  String closeOpenOrdersHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个订单保持未结，明天还会显示。',
    );
    return '$_temp0';
  }

  @override
  String get closeCancelledBefore => '结账前取消';

  @override
  String get orderOrdered => '已下单';

  @override
  String get orderNew => '新增';

  @override
  String orderRound(int round, String time) {
    return '第 $round 轮，$time';
  }

  @override
  String get orderPlace => '下单';

  @override
  String get orderPay => '结账';

  @override
  String orderLinePaid(int count) {
    return '已付 $count';
  }

  @override
  String get orderNewEmpty => '暂无新增';

  @override
  String get orderClearNew => '清空';

  @override
  String get orderNewCleared => '已清空新增';

  @override
  String orderKitchenMissing(String name) {
    return '$name 的厨房单未打印。请到厨房确认。';
  }

  @override
  String get orderKitchenPrint => '打印';

  @override
  String get orderRoundReprint => '再打厨房单';

  @override
  String get orderReasonWrongEntry => '点错了';

  @override
  String get orderReasonGuestDeclined => '客人不要了';

  @override
  String get orderReasonSoldOut => '已售完';

  @override
  String get orderReasonComplaint => '投诉';

  @override
  String get orderReasonNotPaid => '未付款';

  @override
  String get orderCancelTitle => '取消';

  @override
  String orderCancelOpenCount(int count) {
    return '未结 $count 份';
  }

  @override
  String get orderCancelQuantity => '数量';

  @override
  String get orderCancelReason => '原因';

  @override
  String get orderCancelConfirm => '取消';

  @override
  String get orderCancelAllOpen => '取消全部未结';

  @override
  String orderCancelAllQuestion(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '取消全部 $count 份未结菜品？',
    );
    return '$_temp0此操作无法撤销。';
  }

  @override
  String orderCancelAllNew(int count, String lines) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '“新增”下的 $count 行也会一并移除：$lines。',
    );
    return '$_temp0';
  }

  @override
  String get orderCancelAllConfirm => '全部取消';

  @override
  String get orderCancelBack => '返回';

  @override
  String get orderCancelChefOnly => '只有店长可以取消已点菜品。';

  @override
  String get orderPayAll => '全部';

  @override
  String get orderPayAllHint => '全部未结菜品打一张小票';

  @override
  String get orderPaySplit => '分开付';

  @override
  String get orderPaySplitHint => '逐份分到几张小票';

  @override
  String get orderSplitTitle => '分开付';

  @override
  String get orderSplitTable => '桌上';

  @override
  String get orderSplitBill => '本张账单';

  @override
  String get orderSplitTakeAll => '全部';

  @override
  String get orderSplitContinue => '下一步';

  @override
  String get orderSplitBack => '返回';

  @override
  String get orderSplitTableEmpty => '全部都在本张账单上。';

  @override
  String get orderSplitBillEmpty => '点一下桌上的菜品，放到这里。';

  @override
  String orderSplitRow(
    int quantity,
    String details,
    String amount,
    String column,
    String target,
  ) {
    return '$quantity份$details，$amount欧元，$column，点按移到$target';
  }

  @override
  String get orderPayBack => '返回';

  @override
  String get orderPayNextBill => '下一张账单';

  @override
  String get orderPayDone => '完成';

  @override
  String get orderPayChanged => '此订单已更改。请重新选择。';

  @override
  String unclearOrderUnreadable(String name) {
    return '小票无法再重建。请选择“否”：$name 仍未结，可重新收款。如果款项已到 SumUp，请先在 SumUp 应用中退款。';
  }

  @override
  String unclearOrderEffectPaidPrint(String name) {
    return 'Kassa 将小票记为刷卡付款并打印。$name 的这些菜品随后记为已付。';
  }

  @override
  String unclearOrderEffectPaid(String name) {
    return 'Kassa 将小票记为刷卡付款。$name 的这些菜品随后记为已付。';
  }

  @override
  String unclearOrderEffectOpen(String name) {
    return 'Kassa 放弃这笔付款。$name 仍未结，可重新收款；当前小票保持不变。';
  }

  @override
  String get orderInterim => '预结单';

  @override
  String get orderMoveTable => '换桌';

  @override
  String get orderOrderFirst => '请先下单。';

  @override
  String get orderNothingOpen => '没有未结项目。';

  @override
  String get orderInterimPrinting => '正在打印预结单…';

  @override
  String get orderInterimPrinted => '预结单已打印。';

  @override
  String get orderInterimNotRecorded => '预结单已打印，但没有记入记录。';

  @override
  String get orderInterimFailed => '预结单没有打印成功。请再试一次。';

  @override
  String get orderMoveNoFreeTable => '没有空桌。';

  @override
  String get bonsTabReceipts => '小票';

  @override
  String get bonsTabOrders => '订单';

  @override
  String get bonsOrderOpen => '未结';

  @override
  String get bonsOrderPaid => '已结账';

  @override
  String get bonsOrderCancelled => '已取消';

  @override
  String get bonsOrdersNone => '今天还没有订单。';

  @override
  String get bonsOrderNothingSelected => '点按一个订单即可查看其记录。';

  @override
  String get bonsLogOpened => '已开单';

  @override
  String bonsLogRound(int round, String lines) {
    return '第 $round 轮：$lines';
  }

  @override
  String bonsLogCancelled(String lines, String reason) {
    return '已取消：$lines，$reason';
  }

  @override
  String bonsLogInterim(String amount) {
    return '预结单 $amount';
  }

  @override
  String bonsLogMoved(String from, String to) {
    return '$from 现为 $to';
  }

  @override
  String bonsLogPaid(int number, String amount) {
    return '用小票 $number 结账：$amount';
  }

  @override
  String bonsLogPaymentVoided(int number) {
    return '小票 $number 已作废';
  }

  @override
  String get bonsLogReopened => '已重新打开';

  @override
  String get bonsLogClosed => '已结束';

  @override
  String get bonsLogOther => '其他记录';

  @override
  String get bonsLogBack => '返回记录';

  @override
  String bonsVoidReopensAt(String name) {
    return '这些项目随后会在$name重新变为未结。';
  }

  @override
  String get bonsVoidReopensCounter => '这些项目随后会作为柜台订单重新变为未结。';

  @override
  String get kitchenStationBar => '吧台';

  @override
  String get kitchenStationSchank => '酒水台';

  @override
  String get kitchenStationGrill => '烧烤';

  @override
  String get kitchenStationPizza => '披萨';

  @override
  String get kitchenStationSushi => '寿司';

  @override
  String get kitchenStationCold => '冷菜';

  @override
  String get kitchenStationDessert => '甜品';

  @override
  String get kitchenStationKitchen2 => '厨房 2';

  @override
  String kitchenCourseHold(int number) {
    return '第$number道：等叫';
  }

  @override
  String get kitchenCall => '起菜';

  @override
  String kitchenCourse(int number) {
    return '第$number道';
  }

  @override
  String get stationKitchen => '厨房';

  @override
  String get stationBar => '吧台';

  @override
  String get stationSchank => '酒水台';

  @override
  String get stationGrill => '烧烤';

  @override
  String get stationPizza => '披萨';

  @override
  String get stationSushi => '寿司';

  @override
  String get stationCold => '冷菜';

  @override
  String get stationDessert => '甜品';

  @override
  String get stationKitchen2 => '厨房 2';

  @override
  String stationSlipMissing(String station) {
    return '厨房单未打印：$station';
  }

  @override
  String stationNotPrinted(String stations) {
    return '厨房单未打印：$stations';
  }

  @override
  String stationSlipMissingHint(String name, String station) {
    return '$name 的厨房单未打印。请到档口 $station 确认。';
  }

  @override
  String get stationAdd => '再加一个档口';

  @override
  String get stationSheetTitle => '档口';

  @override
  String get stationPrints => '打印';

  @override
  String get stationOwnPrinter => '独立打印机';

  @override
  String get stationNoPrinter => '未设置打印机。此档口不会打印厨房单。';

  @override
  String get stationRemove => '移除档口';

  @override
  String stationRemoveQuestion(String name) {
    return '移除档口$name？它的分类之后回到厨房。该档口还没打出的厨房单会被隐藏。';
  }

  @override
  String get stationRemoveConfirm => '移除';

  @override
  String get stationRemoveBack => '返回';

  @override
  String stationRemoveBlocked(int count) {
    return '要等没有未结订单后才能移除。未结：$count。';
  }

  @override
  String get stationNone => '不出单';

  @override
  String get stationCategories => '各分类的档口';

  @override
  String get courseSetting => '分道上菜';

  @override
  String get courseSettingHelp => '前菜和主菜一起下单，厨房等起菜后再做。';

  @override
  String courseBlocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '有 $count 个订单还有一道在等叫。请先起菜。',
    );
    return '$_temp0';
  }

  @override
  String get courseNext => '下一道';

  @override
  String courseNumber(int n) {
    return '第$n道';
  }

  @override
  String courseWaitingMark(int n) {
    return '等叫 · 第$n道';
  }

  @override
  String get courseRemove => '删除分隔线';

  @override
  String courseCall(int n) {
    return '起第$n道';
  }

  @override
  String courseWaiting(int n) {
    return '第$n道等叫';
  }

  @override
  String courseCalledLog(int n) {
    return '第$n道已起';
  }

  @override
  String get courseCallFailed => '起菜未保存，请再试一次。';

  @override
  String get soldOutToday => '今日售罄';

  @override
  String get soldOutBack => '恢复供应';

  @override
  String get soldOutLabel => '售罄';

  @override
  String get soldOutLockToday => '今日停售';

  @override
  String soldOutCloseHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '今天有 $count 件商品售罄，明天恢复供应。',
    );
    return '$_temp0';
  }

  @override
  String get soldOutLockFailed => '已取消，该商品未停售。';

  @override
  String openOrdersNotice(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个订单未结',
    );
    return '$_temp0';
  }

  @override
  String get openOrdersOpen => '打开';

  @override
  String get openOrdersBack => '返回收银';

  @override
  String orderDoneToast(String name) {
    return '$name 已完成。';
  }

  @override
  String get roomSectionTitle => '区域';

  @override
  String get roomEmptyHint => '有多个区域？先添加第一个。';

  @override
  String get roomAdd => '添加区域';

  @override
  String get roomSheetTitle => '区域';

  @override
  String get roomFirstTable => '起始桌号';

  @override
  String get roomCount => '数量';

  @override
  String roomRange(int first, int last) {
    return '$first 至 $last 号桌';
  }

  @override
  String roomRangeOne(int number) {
    return '$number 号桌';
  }

  @override
  String get roomRemove => '删除区域';

  @override
  String roomRemoveQuestion(String name) {
    return '删除区域$name？';
  }

  @override
  String get roomRemoveConfirm => '移除';

  @override
  String get roomRemoveBack => '返回';

  @override
  String roomRemoveBlocked(int count) {
    return '要等该区域没有未结订单后才能删除。未结：$count。';
  }

  @override
  String get roomTablesHint => '桌号在各区域中设置。';

  @override
  String get roomNameLokal => '店内';

  @override
  String get roomNameGastgarten => '花园';

  @override
  String get roomNameTerrasse => '露台';

  @override
  String get roomNameBar => '吧台';

  @override
  String get roomNameSaal => '大厅';

  @override
  String get roomNameStueberl => '小厅';

  @override
  String get roomNameWintergarten => '阳光房';

  @override
  String get roomNameOben => '楼上';

  @override
  String get roomNameKeller => '地下室';

  @override
  String get roomNameNebenraum => '侧厅';

  @override
  String roomTabBusy(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 张桌已占用',
    );
    return '$name，$_temp0';
  }

  @override
  String get planArrange => '摆放';

  @override
  String get planArrangeDone => '完成';

  @override
  String get planArrangeHint => '先点桌子，再点位置。';

  @override
  String get planNoSpace => '这里放不下。';

  @override
  String get planShapeSquare => '方形';

  @override
  String get planShapeRound => '圆形';

  @override
  String get planShapeWide => '横向';

  @override
  String get planShapeTall => '纵向';

  @override
  String get planTakeOut => '移出平面图';

  @override
  String get planSelected => '已选';

  @override
  String planCell(int column, int row) {
    return '第 $column 列，第 $row 行';
  }

  @override
  String get allergenRowLabel => '过敏原';

  @override
  String get allergenNotRecorded => '未登记';

  @override
  String get allergenNone => '无';

  @override
  String get allergenSave => '保存';

  @override
  String get allergenSaveNone => '保存：无过敏原';

  @override
  String get allergenReset => '改回未登记';

  @override
  String get allergenResetQuestion => '删除已登记的过敏原？该商品将恢复为“未登记”。';

  @override
  String get allergenResetBack => '返回';

  @override
  String get allergenResetConfirm => '删除';

  @override
  String get allergenBack => '返回';

  @override
  String get allergenNameA => '含麸质谷物';

  @override
  String get allergenNameB => '甲壳类';

  @override
  String get allergenNameC => '蛋类';

  @override
  String get allergenNameD => '鱼类';

  @override
  String get allergenNameE => '花生';

  @override
  String get allergenNameF => '大豆';

  @override
  String get allergenNameG => '奶类或乳糖';

  @override
  String get allergenNameH => '坚果';

  @override
  String get allergenNameL => '芹菜';

  @override
  String get allergenNameM => '芥末';

  @override
  String get allergenNameN => '芝麻';

  @override
  String get allergenNameO => '亚硫酸盐';

  @override
  String get allergenNameP => '羽扇豆';

  @override
  String get allergenNameR => '软体动物';

  @override
  String get allergenPrint => '打印过敏原表';

  @override
  String get allergenPrinted => '过敏原表已打印。';

  @override
  String get allergenSoldOutNone => '14 种主要过敏原均无（以菜单为准）';

  @override
  String get allergenSoldOutUnknown => '过敏原未登记';

  @override
  String get stationPrinterSearch => '搜索打印机';

  @override
  String get handOverTable => '转交餐桌';

  @override
  String get handOverCounter => '转交订单';

  @override
  String get handOverLocked => '刷卡付款未完成。';

  @override
  String get handOverChef => '店长权限';

  @override
  String handOverDone(String name, String to) {
    return '$name现在归 $to 负责。';
  }

  @override
  String get handOverFailed => '没有成功。请再看一下。';

  @override
  String orderLogHandedOver(String from, String to) {
    return '由 $from 转交给 $to';
  }

  @override
  String get staffCardTitle => '员工';

  @override
  String get staffCardAccess => '谁可以打开已占用的餐桌？';

  @override
  String get staffCardAccessOwn => '仅限负责人';

  @override
  String get staffCardLogout => '每次下单后退出登录';

  @override
  String get staffCardLogoutHelp => '下单后和收款后，收银机会再次要求输入 PIN。';

  @override
  String get staffCardTipPayout => '刷卡小费以现金支付';

  @override
  String get staffCardTipPayoutHelp => '结算会将其从“应上交现金”中扣除。';

  @override
  String tablesNotYours(String name, String owner) {
    return '$name由 $owner 负责。';
  }

  @override
  String get tablesFilterAll => '全部';

  @override
  String get tablesFilterMine => '我的';

  @override
  String get settlementTitle => '结算';

  @override
  String get settlementMine => '我的结算';

  @override
  String get settlementTotal => '合计';

  @override
  String get settlementCardTip => '刷卡小费';

  @override
  String get settlementOpen => '未结';

  @override
  String settlementOpenTables(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 张桌',
    );
    return '$_temp0';
  }

  @override
  String get settlementHandOverAll => '全部转交';

  @override
  String get settlementPrinted => '结算已打印。';

  @override
  String get settlementCashDue => '应上交现金';

  @override
  String settlementTipOwed(String amount) {
    return '你还可拿到 $amount 小费。';
  }

  @override
  String settlementTipOwedFor(String name, String amount) {
    return '$name还可拿到 $amount 小费。';
  }

  @override
  String get settlementStaffToday => '今日员工';

  @override
  String handOverAllDone(int count, String to) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 张桌现在归 $to 负责。',
    );
    return '$_temp0';
  }

  @override
  String handOverAllSkipped(int n) {
    return '$n 张未转交：刷卡付款未完成。';
  }

  @override
  String get setupHandheld => '作为手持设备连接';

  @override
  String get setupHandheldHint => '使用收银机上的二维码';

  @override
  String get handheldScanHint => '扫描收银机上的二维码：设置、手持设备、连接手持设备。';

  @override
  String get handheldBack => '返回';

  @override
  String get handheldConnecting => '正在连接…';

  @override
  String handheldPaired(String name, int number) {
    return '已连接到 $name。此设备是手持设备 $number。';
  }

  @override
  String get handheldUnreachable => '在此 Wi-Fi 网络中无法连接到收银机。';

  @override
  String get handheldCodeExpired => '此二维码已失效。请在收银机上显示新的二维码。';

  @override
  String handheldNeedsVersion(String version) {
    return '此手持设备需要版本 $version。';
  }

  @override
  String get handheldCameraDenied => 'Kassa 无权使用相机。';

  @override
  String get handheldCameraRetry => '再试一次';

  @override
  String get handheldScanAgain => '再扫描一次';

  @override
  String handheldNumber(int number) {
    return '手持设备 $number';
  }

  @override
  String linkOnline(String name) {
    return '已连接到 $name';
  }

  @override
  String get linkConnecting => '正在连接…';

  @override
  String get linkOffline => '未连接到收银机';

  @override
  String get handheldCardTitle => '手持设备';

  @override
  String get handheldCardHelp => '服务员用手机在桌边点单。收银机必须保持开启。';

  @override
  String get handheldCardPair => '连接手持设备';

  @override
  String get handheldCardConnected => '已连接';

  @override
  String handheldCardLastSeen(String time) {
    return '最后在线时间 $time';
  }

  @override
  String get handheldCardNeverSeen => '未连接';

  @override
  String get handheldCardListenError => '收银机无法在 Wi-Fi 中监听。手持设备目前无法连接。';

  @override
  String get handheldCardRemove => '移除';

  @override
  String handheldCardRemoved(int number) {
    return '手持设备 $number 已移除。';
  }

  @override
  String handheldCardNowConnected(int number) {
    return '手持设备 $number 已连接。';
  }

  @override
  String get handheldPairHint => '在手持设备上打开 Kassa，点击“作为手持设备连接”，然后扫描此二维码。';

  @override
  String get handheldPairValid => '此二维码五分钟内有效，仅限一台设备使用。';

  @override
  String get handheldPairClose => '关闭';

  @override
  String get handheldPairNoWifi => '收银机未连接任何 Wi-Fi 网络。';

  @override
  String get handheldPairExpired => '二维码已过期。';

  @override
  String get handheldPairNewCode => '新二维码';

  @override
  String get handheldPairFailed => '无法生成二维码。';

  @override
  String get handheldPairQr => '用于连接手持设备的二维码';

  @override
  String handheldPinPaused(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '错误的 PIN 次数过多。还需等待 $n 秒。',
    );
    return '$_temp0';
  }

  @override
  String get handheldLogout => '退出登录';

  @override
  String get handheldCounterNew => '柜台点单';

  @override
  String handheldSlipMissing(String name) {
    return '厨房单未打印：$name';
  }

  @override
  String handheldNewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '新增中有 $count 件商品',
    );
    return '$_temp0';
  }

  @override
  String get handheldTabMenu => '菜单';

  @override
  String handheldTabOrdered(int count) {
    return '已下单（$count）';
  }

  @override
  String get handheldSending => '正在发送…';

  @override
  String handheldPlaced(String name) {
    return '$name：已下单。';
  }

  @override
  String get handheldRefusedMenuChanged => '菜单已更改。请查看后重新下单。';

  @override
  String handheldRefusedSoldOut(String names) {
    return '售罄：$names。';
  }

  @override
  String handheldRefusedNotOnMenu(String names) {
    return '已不在菜单上：$names。';
  }

  @override
  String handheldRefusedLocked(String name) {
    return '$name正在进行刷卡支付。';
  }

  @override
  String get handheldRefusedChanged => '该桌已有变动。';

  @override
  String get handheldRefusedFailed => '收银机无法保存。请再试一次。';

  @override
  String get handheldRefusedNotAllowed => '不允许此操作。';

  @override
  String get handheldRefusedNoPrinter => '收银机未设置小票打印机。';

  @override
  String get handheldRefusedNothing => '新增中没有内容。';

  @override
  String handheldLineRemoved(String name) {
    return '已移除 $name。';
  }

  @override
  String handheldRefusedTableTaken(String name) {
    return '$name已被占用。';
  }

  @override
  String get handheldNoAnswer => '收银机没有回应。以屏幕显示的状态为准。';

  @override
  String handheldInterimSent(String name) {
    return '$name的预结单正在收银机打印。';
  }

  @override
  String handheldInterimFailed(String name) {
    return '$name的预结单未打印。';
  }

  @override
  String get handheldOrderedEmpty => '尚未下单。';

  @override
  String handheldStaleAt(String time) {
    return '$time 时的状态';
  }

  @override
  String get handheldPlaceWaiting => '尚未送到厨房。正在等待收银机…';

  @override
  String get handheldInDoubt => '订单是否已送达，将在收银机回应后显示。';

  @override
  String handheldNotPlacedYet(String name) {
    return '$name 尚未下单。请再次点击“下单”。';
  }

  @override
  String handheldCheckIfPlaced(String name) {
    return '请在收银机上查看 $name 是否已下单。';
  }

  @override
  String get handheldNotFound => '未找到收银机。收银机是否已开启并连接在同一 Wi-Fi？';

  @override
  String get handheldSearchAgain => '重新搜索';

  @override
  String get handheldRescan => '重新扫描';

  @override
  String get handheldRemoved => '此手持设备已不再登记在收银机上。';

  @override
  String get handheldTryAgain => '重试';

  @override
  String get handheldSignInAgain => '请重新登录。';

  @override
  String get handheldRefusedCounting => '收银机正在日结。请稍等。';

  @override
  String get handheldPayAtRegister => '请在收银机收款。';

  @override
  String get handheldPayTooLittle => '收款金额少于应付金额。';

  @override
  String get handheldPayOpen => '未付';

  @override
  String handheldSplitCount(int chosen, int open) {
    return '$chosen / $open';
  }

  @override
  String handheldSplitSum(int count) {
    return '本张账单：$count 件';
  }

  @override
  String get handheldSplitLess => '退回一件';

  @override
  String get handheldPayBooking => '正在入账…';

  @override
  String get handheldPayWaiting => '正在等待收银机…';

  @override
  String get handheldCardAtRegister => '刷卡请到收银机。';

  @override
  String get handheldPaidPrinting => '小票正在收银机打印。';

  @override
  String get handheldPaidOfflinePrinting => '无网络。小票正在收银机打印。';

  @override
  String get handheldPaidPrintAtRegister => '请在收银机打印小票。';

  @override
  String get handheldPayNotStored => '此手持设备无法保存付款。请在收银机收款。';

  @override
  String get handheldPaidScan => '请客人扫描二维码。';

  @override
  String handheldPaidTitle(String name, int number) {
    return '$name · 小票 $number';
  }

  @override
  String handheldPaidDone(String name) {
    return '$name：已付款。';
  }

  @override
  String get handheldPayInDoubt => '付款是否已入账，将在收银机回应后显示。';

  @override
  String handheldPayLineSent(String name) {
    return '$name：付款是否已入账，将在收银机回应后显示。';
  }

  @override
  String handheldPayLinePaid(String name, String change) {
    return '$name：已付款。找零 $change';
  }

  @override
  String handheldPayLineNotPaid(String name) {
    return '$name 尚未付款。请再次点击“完成”。';
  }

  @override
  String handheldPayLineCheck(String name) {
    return '请在收银机上查看 $name 是否已付款。';
  }

  @override
  String get handheldPayLineShow => '显示小票';

  @override
  String get handheldPayLineOk => '知道了';

  @override
  String handheldPayLineMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '还有 $count 条',
    );
    return '$_temp0';
  }

  @override
  String get handheldSettlementReload => '重新加载';

  @override
  String get handheldSettlementNoAnswer => '收银机没有回应。';

  @override
  String get handheldSettlementPrinting => '结算单正在收银机打印。';

  @override
  String settingsVersionImbiss(String version) {
    return 'Kassa Imbiss 版本 $version';
  }

  @override
  String settingsVersionGastro(String version) {
    return 'Kassa Gastro 版本 $version';
  }

  @override
  String get stockTitle => '库存';

  @override
  String get stockViewStock => '现有库存';

  @override
  String get stockViewShopping => '需补货';

  @override
  String stockViewShoppingCount(int count) {
    return '需补货 ($count)';
  }

  @override
  String get stockViewRecipes => '配方';

  @override
  String get stockNew => '新增库存品';

  @override
  String get stockNewTitle => '库存品名称';

  @override
  String get stockNext => '下一步';

  @override
  String get stockUnitTitle => '单位';

  @override
  String get stockUnitQuestion => '这个库存品怎么计量？';

  @override
  String get stockUnitPiece => '个';

  @override
  String get stockUnitPieceHelp => '饼、罐装、瓶装';

  @override
  String get stockUnitKg => '千克';

  @override
  String get stockUnitKgHelp => '肉、生菜、米饭（配方用克）';

  @override
  String get stockUnitLiter => '升';

  @override
  String get stockUnitLiterHelp => '酱汁、油（配方用毫升）';

  @override
  String get stockSymbolPiece => '个';

  @override
  String get stockEmptyTitle => '还没有库存品';

  @override
  String get stockEmptyBody => '添加食材和饮料。之后每次销售都会按配方扣减。';

  @override
  String get stockStatusEmpty => '已用完';

  @override
  String get stockStatusLow => '需补货';

  @override
  String get stockDelivery => '进货';

  @override
  String get stockCounted => '盘点';

  @override
  String get stockWaste => '报损';

  @override
  String get stockEntryDelivery => '进了多少？';

  @override
  String get stockEntryCount => '现在有多少？';

  @override
  String get stockEntryWaste => '损耗了多少？';

  @override
  String stockCountHelp(String amount) {
    return '目前：$amount';
  }

  @override
  String get stockMin => '最低库存';

  @override
  String get stockMinHelp => '低于此数量时，该库存品会出现在采购清单上。';

  @override
  String get stockTarget => '补货至';

  @override
  String get stockTargetHelp => '采购后应有的数量。不填时为最低库存的两倍。';

  @override
  String get stockPack => '包装规格';

  @override
  String get stockPackHelp => '一箱或一包里的数量。采购清单会向上取整到整包。';

  @override
  String get stockNotSet => '未设置';

  @override
  String get stockUnitLocked => '第一次记账后就不能再改单位了。';

  @override
  String get stockUsedIn => '用于';

  @override
  String get stockUsedNowhere => '还没有用在任何配方里。';

  @override
  String get stockRemove => '移除库存品';

  @override
  String stockRemoved(String name) {
    return '已移除$name。';
  }

  @override
  String get stockRename => '改名';

  @override
  String stockDeliveredToast(String name, String amount) {
    return '$name：进货 $amount。';
  }

  @override
  String stockCountedToast(String name, String amount) {
    return '$name：盘点为 $amount。';
  }

  @override
  String stockWasteToast(String name, String amount) {
    return '$name：报损 $amount。';
  }

  @override
  String get stockShoppingEmpty => '库存充足。';

  @override
  String get stockShoppingEmptyBody => '没有低于最低库存的库存品。';

  @override
  String stockShoppingStock(String amount) {
    return '现有 $amount';
  }

  @override
  String stockShoppingBuy(String amount) {
    return '采购：$amount';
  }

  @override
  String get stockShoppingNoAmount => '设置数量';

  @override
  String get stockDelivered => '已到货';

  @override
  String get stockPrint => '打印采购清单';

  @override
  String get stockPrinted => '采购清单已打印。';

  @override
  String get stockRecipeOptions => '选项';

  @override
  String get stockRecipeNone => '无配方';

  @override
  String get stockRecipeNothing => '这里没有内容';

  @override
  String get stockRecipeNothingBody => '请在商品区域添加商品。';

  @override
  String get stockCountSelf => '按件计库存';

  @override
  String get stockCountSelfHelp => '适用于饮料：每卖出一件就扣减 1 件。';

  @override
  String stockCountSelfCategory(int count) {
    return '整个分类按件计库存 ($count)';
  }

  @override
  String stockCountSelfDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已添加 $count 个库存品。',
    );
    return '$_temp0';
  }

  @override
  String get stockRecipeItemHint => '每次销售都会扣减。';

  @override
  String get stockRecipeOptionHint => '选择此选项时扣减。';

  @override
  String get stockAddIngredient => '添加食材';

  @override
  String get stockPickTitle => '选择哪个库存品？';

  @override
  String get stockPickEmpty => '所有库存品都已在配方里。';

  @override
  String stockEntryRecipe(String name) {
    return '每份$name的用量';
  }

  @override
  String stockIngredientRemove(String name) {
    return '移除$name';
  }

  @override
  String stockIngredientRemoved(String name) {
    return '已从配方中移除$name。';
  }
}
