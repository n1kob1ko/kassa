// Stufe 4b-1: die Hauptkassa führt die Aufträge der Handgeräte aus, ohne
// Bildschirm. Ein Auftrag nach dem anderen; jeder höchstens einmal: seine
// Antwort steht in derselben Transaktion in `handheld_commands`, und dieselbe
// Nummer bekommt danach dieselbe Antwort (Spec 5.5). Die Regeln aus 4a
// (wer öffnen und übergeben darf, Stornieren nur Chef, Schloss der
// Kartenzahlung) prüft die Kassa hier selbst. Gedruckt wird erst nach der
// Transaktion, ohne auf den Drucker zu warten.

import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show BooleanExpressionOperators, OrderingTerm;
import 'package:uuid/uuid.dart';

import '../core/app_language.dart' show KitchenMode, RegisterKind;
import '../core/clock.dart';
import '../data/catalog_repository.dart';
import '../data/database.dart';
import '../data/handheld_repository.dart';
import '../data/kitchen_slip_repository.dart';
import '../data/order_repository.dart';
import '../data/receipt_repository.dart';
import '../data/settings_repository.dart';
import '../data/settlement_repository.dart';
import '../data/sold_out_repository.dart';
import '../data/staff_repository.dart';
import '../domain/cart.dart';
import '../domain/catalog.dart';
import '../domain/order.dart';
import '../domain/receipt.dart';
import '../domain/staff.dart';
import '../domain/table_access.dart';
import 'command.dart';

const _uuid = Uuid();

class CommandRunner {
  /// [soldOut] und [clock] gehören zur Kassa, die der Runner bedient; die
  /// Sperren "ausverkauft" liest er in seiner Transaktion direkt aus [db]
  /// (der Strom von [SoldOutRepository] liefe außerhalb), die Zeit der
  /// Antworten nimmt [HandheldRepository] von seiner Uhr.
  ///
  /// Stufe 4b-2a: Ohne [receipts] endet jeder Auftrag für Geld mit
  /// `notAllowed`. [countingDrawer] sagt, ob an der Kassa gerade die Lade
  /// gezählt wird (ohne: nie). [receiptPlan] gibt die Angaben zum Beleg für
  /// die Antwort (ohne: keine). [outputRemoteSale] läuft nach der
  /// Transaktion mit dem neuen Bon (Druck und Senden; ohne: nichts).
  ///
  /// Stufe 4b-2a, Beleg: [printRemote] ("Bon drucken") und [remoteShown]
  /// ("Code gezeigt") laufen nach der Transaktion, nur für einen Bon, den
  /// dasselbe Handgerät an diesem oder dem vorigen Geschäftstag kassiert hat;
  /// [receiptSent] sagt, ob der Server einen Bon hat. Ein `PrintReceipt` mit
  /// `auto` (das Handgerät verlangt den Druck von selbst) geht an
  /// [printRemoteAuto], ohne es an [printRemote]. Ohne [printRemote]
  /// oder [receipts] endet `PrintReceipt`, ohne [remoteShown] oder
  /// [receipts] `ReceiptShown`, ohne [receiptSent] `ReceiptReady` mit
  /// `notAllowed`.
  ///
  /// Stufe 4b-2a, Meine Abrechnung: `GetSettlement` rechnet mit
  /// [settlements] für die Person des Auftrags; [printSettlement] druckt
  /// sie nach der Transaktion wie "Drucken" im Blatt der Kassa. Ohne
  /// [settlements] endet `GetSettlement`, ohne [printSettlement]
  /// `PrintSettlement` mit `notAllowed`.
  CommandRunner({
    required this._db,
    required this._orders,
    required this._settings,
    required this._catalog,
    required SoldOutRepository soldOut,
    required this._staff,
    required this._slips,
    required this._handhelds,
    required Clock clock,
    required this._menuStamp,
    required this._printKitchen,
    required this._printSlip,
    required this._printInterim,
    this._receipts,
    this._countingDrawer,
    this._receiptPlan,
    this._outputRemoteSale,
    this._printRemote,
    this._printRemoteAuto,
    this._remoteShown,
    this._receiptSent,
    this._settlements,
    this._printSettlement,
  });

  final KassaDatabase _db;
  final OrderRepository _orders;
  final SettingsRepository _settings;
  final CatalogRepository _catalog;
  final StaffRepository _staff;
  final KitchenSlipRepository _slips;
  final HandheldRepository _handhelds;
  final String Function(Catalog) _menuStamp;
  final void Function(String orderId, int eventSeq) _printKitchen;
  final void Function(String slipId) _printSlip;
  final void Function(String orderId, Staff staff, String handheldId)
  _printInterim;
  final ReceiptRepository? _receipts;
  final bool Function()? _countingDrawer;
  final Future<Map<String, dynamic>> Function(Receipt receipt)? _receiptPlan;
  final void Function(Receipt receipt)? _outputRemoteSale;
  final void Function(Receipt receipt)? _printRemote;
  final void Function(Receipt receipt)? _printRemoteAuto;
  final void Function(String receiptId)? _remoteShown;
  final Future<bool> Function(String receiptId)? _receiptSent;
  final SettlementRepository? _settlements;
  final void Function(Staff staff)? _printSettlement;

  /// Das Ende der Warteschlange: jeder Auftrag wartet auf den vorigen.
  Future<void> _tail = Future.value();

  /// Die letzte Übergabe je Bestellung über ein Handgerät (wer, von wem, an
  /// wen), für Bestellungen ohne Eintrag `handed_over` im Protokoll (ohne
  /// Einträge steht dort keine Übergabe). Nur im Speicher.
  final Map<String, _HandOver> _handedBy = {};

  Future<T> _queue<T>(Future<T> Function() job) {
    final result = _tail.then((_) => job());
    _tail = result.then((_) {}, onError: (_) {});
    return result;
  }

  /// Führt [command] aus, einen Auftrag nach dem anderen. Gibt es zu
  /// [commandId] schon eine Antwort, kommt sie unverändert zurück und nichts
  /// wird ausgeführt. Ausführen und Antwort speichern sind eine Transaktion.
  /// Ein unerwarteter Fehler: nichts ist geschrieben, Antwort `failed`, nicht
  /// gespeichert. Ein lesender Auftrag ([RemoteCommand.readOnly]) läuft
  /// jedes Mal: Seine Antwort wird weder gesucht noch gespeichert.
  Future<RemoteAnswer> run(
    String commandId,
    RemoteCommand command, {
    required String handheldId,
    required Staff staff,
  }) => _queue(() async {
    try {
      final readOnly = command.readOnly;
      if (!readOnly) {
        final stored = await _stored(commandId);
        if (stored != null) return stored;
      }
      // Was nach der Transaktion geschieht (Drucke, Merkliste); nur, wenn
      // sie gelingt.
      final after = <void Function()>[];
      final answer = await _db.transaction(() async {
        final answer = await _execute(
          commandId,
          command,
          handheldId: handheldId,
          staff: staff,
          after: after,
        );
        if (readOnly) return answer;
        await _handhelds.saveAnswer(
          commandId: commandId,
          handheldId: handheldId,
          staffId: staff.id,
          kind: command.kind,
          answerJson: jsonEncode(answer.toJson()),
        );
        return answer;
      });
      for (final f in after) {
        try {
          f();
        } catch (_) {
          // Ein Druck, der nicht anläuft, zeigt sich als "Küchenbon fehlt".
        }
      }
      return answer;
    } catch (_) {
      return const RemoteAnswer.refused(Refusal.failed);
    }
  });

  /// Die gespeicherte Antwort, null wenn die Kassa den Auftrag nicht kennt.
  /// Reiht sich hinter laufende Aufträge.
  Future<RemoteAnswer?> known(String commandId) =>
      _queue(() => _stored(commandId));

  Future<RemoteAnswer?> _stored(String commandId) async {
    final json = await _handhelds.answerOf(commandId);
    if (json == null) return null;
    return RemoteAnswer.fromJson(jsonDecode(json) as Map<String, dynamic>);
  }

  static const _notAllowed = RemoteAnswer.refused(Refusal.notAllowed);
  static const _changed = RemoteAnswer.refused(Refusal.changed);
  static const _locked = RemoteAnswer.refused(Refusal.locked);
  static const _closed = RemoteAnswer.refused(Refusal.closed);
  static const _menuChanged = RemoteAnswer.refused(Refusal.menuChanged);

  /// Nur innerhalb der Transaktion von [run].
  Future<RemoteAnswer> _execute(
    String commandId,
    RemoteCommand command, {
    required String handheldId,
    required Staff staff,
    required List<void Function()> after,
  }) async {
    final settings = await _settings.current();
    if (settings.registerKind != RegisterKind.restaurant) return _notAllowed;
    // Die Person frisch von der Kassa: es gibt sie noch, mit ihrer Rolle von
    // jetzt.
    final people = await _staff.all();
    final me = people.where((p) => p.id == staff.id).firstOrNull;
    if (me == null) return _notAllowed;
    final ctx = _Context(
      settings: settings,
      me: me,
      people: people,
      kitchenOn: settings.kitchenMode != KitchenMode.off,
    );
    void kitchen(KitchenSlip? slip) {
      if (slip != null) {
        after.add(() => _printKitchen(slip.orderId, slip.eventSeq));
      }
    }

    try {
      switch (command) {
        case PlaceRound():
          return await _placeRound(commandId, command, ctx, kitchen);
        case CancelLine(:final orderId):
          if (settings.orderCancelChefOnly && !me.isChef) return _notAllowed;
          final (order, refused) = await _changeable(orderId, ctx);
          if (order == null) return refused!;
          final r = await _orders.cancel(
            orderId,
            lineId: command.lineId,
            quantity: command.quantity,
            reason: command.reason,
            staff: me,
            kitchenOn: ctx.kitchenOn,
          );
          kitchen(r.slip);
          return const RemoteAnswer.ok();
        case CallCourse(:final orderId):
          final (order, refused) = await _changeable(orderId, ctx);
          if (order == null) return refused!;
          if (order.nextWaitingCourse == null) return _changed;
          final r = await _orders.callCourse(
            orderId,
            staff: me,
            kitchenOn: ctx.kitchenOn,
          );
          kitchen(r.slip);
          return RemoteAnswer.ok({'course': r.course});
        case MoveTable(:final orderId):
          final (order, refused) = await _changeable(orderId, ctx);
          if (order == null) return refused!;
          final r = await _orders.moveToTable(
            orderId,
            command.table,
            staff: me,
            kitchenOn: ctx.kitchenOn,
          );
          kitchen(r.slip);
          return const RemoteAnswer.ok();
        case HandOverOrder(:final orderId):
          final (order, refused) = await _changeable(orderId, ctx);
          if (order == null) return refused!;
          if (!canHandOver(
            access: settings.tableAccess,
            staff: me,
            ownerId: order.ownerId,
            staffIds: ctx.staffIds,
            locked: order.isLocked,
          )) {
            return RemoteAnswer.refused(Refusal.notYours, {
              'ownerName': order.ownerName,
            });
          }
          final to = people
              .where((p) => p.id == command.toStaffId)
              .firstOrNull;
          if (to == null) return _changed;
          await _orders.handOver(orderId, to: to, by: me);
          after.add(
            () => _handedBy[orderId] = (
              by: me.id,
              fromId: order.ownerId,
              fromName: order.ownerName,
              toId: to.id,
            ),
          );
          return RemoteAnswer.ok({
            'fromId': order.ownerId,
            'fromName': order.ownerName,
          });
        case HandBackOrder(:final orderId):
          final order = await _orders.find(orderId);
          if (order == null) return const RemoteAnswer.ok({'count': 0});
          // Ziel und Name kommen von der Kassa (die letzte Übergabe an die
          // jetzt zuständige Person); das Handgerät nennt sie nur zum
          // Vergleich.
          final last = await _lastHandOver(order);
          if (last == null) return _changed;
          if (!me.isChef && last.by != me.id) return _notAllowed;
          if (command.backStaffId != last.fromId) return _changed;
          final backName =
              people.where((p) => p.id == last.fromId).firstOrNull?.name ??
              last.fromName;
          final count = await _orders.handBack(
            [orderId],
            ownerId: order.ownerId,
            backId: last.fromId,
            backName: backName,
            by: me,
          );
          return RemoteAnswer.ok({'count': count});
        case PrintInterim(:final orderId):
          final order = await _orders.find(orderId);
          if (order == null || order.state != OrderState.open) {
            return _changed;
          }
          if (order.isLocked) return _locked;
          if (!ctx.mayOpen(order.ownerId)) return _notYours(order);
          if (!order.hasOpen) return _changed;
          if (settings.printerKind == PrinterKind.none) {
            return const RemoteAnswer.refused(Refusal.noPrinter);
          }
          after.add(() => _printInterim(orderId, me, handheldId));
          return const RemoteAnswer.ok();
        case PrintSlip(:final slipId):
          final slip = await _slips.find(slipId);
          if (slip != null &&
              (slip.state == KitchenSlipState.pending ||
                  slip.state == KitchenSlipState.failed)) {
            // Läuft sein Druck schon, druckt die Kassa ihn nicht zweimal
            // (OrderKitchen.printSlip).
            after.add(() => _printSlip(slipId));
          }
          return const RemoteAnswer.ok();
        case PayCash():
          return await _payCash(command, ctx, after, handheldId);
        case PrintReceipt(:final receiptId, :final auto):
          final printReceipt = auto
              ? _printRemoteAuto ?? _printRemote
              : _printRemote;
          final receipt = printReceipt == null
              ? null
              : await _ownReceipt(receiptId, handheldId);
          if (printReceipt == null || receipt == null) return _notAllowed;
          if (settings.printerKind == PrinterKind.none) {
            return const RemoteAnswer.refused(Refusal.noPrinter);
          }
          // Läuft der Druck dieses Bons schon, druckt SaleService ihn nicht
          // noch einmal (bei auto auch nicht, wenn er schon einen Beleg hat).
          after.add(() => printReceipt(receipt));
          return const RemoteAnswer.ok();
        case ReceiptShown(:final receiptId):
          final shown = _remoteShown;
          if (shown == null ||
              await _ownReceipt(receiptId, handheldId) == null) {
            return _notAllowed;
          }
          after.add(() => shown(receiptId));
          return const RemoteAnswer.ok();
        case ReceiptReady(:final receiptId):
          final sent = _receiptSent;
          if (sent == null) return _notAllowed;
          // Ohne Bondrucker steht der Code wie an der Kassa sofort da.
          if (settings.printerKind == PrinterKind.none) {
            return const RemoteAnswer.ok({'ready': true});
          }
          return RemoteAnswer.ok({'ready': await sent(receiptId)});
        case GetSettlement():
          // Lesend: läuft jedes Mal neu, auch während die Lade gezählt wird.
          // Immer die Person des Auftrags; eine andere kann er nicht nennen.
          final settlements = _settlements;
          if (settlements == null) return _notAllowed;
          final s = await settlements.of(me.id, name: me.name);
          return RemoteAnswer.ok({
            'staffName': s.staffName,
            'receiptCount': s.receiptCount,
            'cashCents': s.cashCents,
            'cardCents': s.cardCents,
            'voucherCents': s.voucherCents,
            'cardTipCents': s.cardTipCents,
            'voidCount': s.voidCount,
            'voidedCents': s.voidedCents,
            'openCount': s.openCount,
            'openCents': s.openCents,
            'tipPayoutCash': settings.tipPayoutCash,
          });
        case PrintSettlement():
          final printSettlement = _printSettlement;
          if (printSettlement == null) return _notAllowed;
          if (settings.printerKind == PrinterKind.none) {
            return const RemoteAnswer.refused(Refusal.noPrinter);
          }
          after.add(() => printSettlement(me));
          return const RemoteAnswer.ok();
      }
    } on OrderLockedException {
      return _locked;
    } on OrderClosedException {
      return _closed;
    } on TableTakenException {
      return const RemoteAnswer.refused(Refusal.tableTaken);
    } on QuantityNotOpenException {
      return _changed;
    } on NothingToOrderException {
      return const RemoteAnswer.refused(Refusal.nothingToOrder);
    }
  }

  Future<RemoteAnswer> _placeRound(
    String commandId,
    PlaceRound command,
    _Context ctx,
    void Function(KitchenSlip?) kitchen,
  ) async {
    final catalog = await _catalog.current();
    if (catalog == null || _menuStamp(catalog) != command.menuStamp) {
      return _menuChanged;
    }
    if (command.lines.isEmpty) {
      return const RemoteAnswer.refused(Refusal.nothingToOrder);
    }
    // Nur die erlaubten Felder: kein Preis, kein Rabatt, kein freier Betrag,
    // kein Pfand zurück, kein Gutschein.
    final cart = Cart.fromJson({
      'lines': [
        for (final l in command.lines)
          {
            'lineId': l.lineId,
            'itemId': l.itemId,
            'quantity': l.quantity,
            'optionIds': [...l.optionIds],
            if (l.course != 0) 'course': l.course,
          },
      ],
    }, catalog);
    if (!_matches(cart, command.lines, catalog)) return _menuChanged;
    // Direkt gelesen (siehe Konstruktor).
    final sold = {
      for (final r in await _db.select(_db.soldOutItemRows).get()) r.itemId,
    };
    final soldIds = <String>{
      for (final l in cart.lines)
        if (sold.contains(l.item.id)) l.item.id,
    }.toList();
    if (soldIds.isNotEmpty) {
      return RemoteAnswer.refused(Refusal.soldOut, {'itemIds': soldIds});
    }

    final String orderId;
    final OrderKind kind;
    final int number;
    switch (command.place) {
      case TablePlace(number: final n):
        final open = await _openAtTable(n);
        if (open != null) {
          final (order, refused) = await _changeable(open, ctx);
          if (order == null) return refused!;
          orderId = order.id;
        } else {
          orderId = _uuid.v4();
        }
        kind = OrderKind.table;
        number = n;
      case CounterNewPlace():
        orderId = _uuid.v4();
        kind = OrderKind.counter;
        number = await _orders.nextCounterNumber();
      case OrderPlace(orderId: final id):
        final (order, refused) = await _changeable(id, ctx);
        if (order == null) return refused!;
        orderId = order.id;
        kind = order.kind;
        number = order.number;
    }
    final placed = await _orders.placeRemoteRound(
      orderId: orderId,
      kind: kind,
      number: number,
      roundId: commandId,
      lines: cart,
      staff: ctx.me,
      kitchenOn: ctx.kitchenOn,
      kitchenSkipCategories: ctx.settings.kitchenSkipCategories,
    );
    kitchen(placed.slip);
    return RemoteAnswer.ok({
      'orderId': placed.order.id,
      'kind': placed.order.kind.wire,
      'number': placed.order.number,
      'round': placed.round,
    });
  }

  /// Bar kassieren (Spec 5.3, 5.4), in dieser Reihenfolge: ohne Bons
  /// `notAllowed`; gibt es den Bon [PayCash.receiptId] schon, ist die Antwort
  /// die zu ihm (gleiche Bestellung und Summe, und [handheldId] hat ihn
  /// selbst gebucht) oder `changed`; sonst Lade
  /// wird gezählt, Bestellung änderbar, Stück offen, Summe der Kassa gleich
  /// der des Handgeräts, Gegeben reicht; dann der Bon wie an der Kassa
  /// ([ReceiptRepository.finalizeCashSale]) in der Transaktion von [run].
  /// Druck und Senden ([_outputRemoteSale]) erst danach.
  Future<RemoteAnswer> _payCash(
    PayCash command,
    _Context ctx,
    List<void Function()> after,
    String handheldId,
  ) async {
    final receipts = _receipts;
    if (receipts == null) return _notAllowed;
    // Dieselbe Kennung schreibt nie zwei Bons (auch unter neuer Nummer).
    final existing = await receipts.find(command.receiptId);
    if (existing != null) {
      // Den Bon der Kassa oder eines anderen Handgeräts übernimmt niemand.
      // Ohne Grenze des Geschäftstags: dasselbe Handgerät fragt nach seinem
      // eigenen Bon, solange seine Antwort gespeichert ist.
      if (existing.kind != ReceiptKind.sale ||
          existing.orderId != command.orderId ||
          existing.totalCents != command.expectDueCents ||
          existing.cashPayment == null ||
          !await _paidBy(command.receiptId, handheldId, recentOnly: false)) {
        return _changed;
      }
      return _answerAfterReceipt(existing);
    }
    if (_countingDrawer?.call() ?? false) {
      return const RemoteAnswer.refused(Refusal.counting);
    }
    final (order, refused) = await _changeable(command.orderId, ctx);
    if (order == null) return refused!;
    final byId = {for (final l in order.lines) l.id: l};
    final units = <({OrderLine line, int quantity})>[];
    final seen = <String>{};
    for (final u in command.units) {
      final line = byId[u.lineId];
      if (line == null ||
          !seen.add(u.lineId) ||
          u.quantity < 1 ||
          u.quantity > line.openQuantity) {
        return _changed;
      }
      units.add((line: line, quantity: u.quantity));
    }
    if (units.isEmpty) return _changed;
    // In der Reihenfolge der Bestellung, wie an der Kassa beim getrennten
    // Zahlen (`SplitScreen`): derselbe Bon, wie auch immer das Handgerät
    // die Stück schickt.
    final place = {
      for (final (i, l) in order.openLines.indexed) l.id: i,
    };
    units.sort((a, b) => place[a.line.id]!.compareTo(place[b.line.id]!));
    final cart = Cart.forOrder(
      CartOrderRef(orderId: order.id, name: order.nameDe),
      units,
    );
    final due = cart.pricing.dueCents;
    if (due <= 0) return const RemoteAnswer.refused(Refusal.payAtRegister);
    if (due != command.expectDueCents) {
      return RemoteAnswer.refused(Refusal.changed, {'dueCents': due});
    }
    if (command.givenCents < due) {
      return const RemoteAnswer.refused(Refusal.tooLittle);
    }
    final Receipt receipt;
    try {
      // Die Person des Bons ist die des Auftrags (frisch von der Kassa).
      receipt = await receipts.finalizeCashSale(
        saleId: command.receiptId,
        cart: cart,
        givenCents: command.givenCents,
        staff: ctx.me,
      );
    } on OrderPaymentConflictException {
      return _changed;
    } on OrderClosedException {
      return _changed;
    } on OrderLockedException {
      return _changed;
    }
    final answer = await _answerAfterReceipt(receipt);
    final output = _outputRemoteSale;
    if (output != null) after.add(() => output(receipt));
    return answer;
  }

  /// Der Bon [receiptId], wenn das Handgerät [handheldId] ihn an diesem
  /// oder dem vorigen Geschäftstag kassiert hat: Es gibt eine gemerkte
  /// Antwort `ok` auf einen Auftrag `payCash` dieses Geräts mit dieser
  /// Kennung, nicht älter als der Beginn des vorletzten Geschäftstags (die
  /// zwei jüngsten Tage, offen oder abgeschlossen; der Tagesabschluss löscht
  /// erst, was davor liegt). Sonst null.
  Future<Receipt?> _ownReceipt(String receiptId, String handheldId) async {
    final receipts = _receipts;
    if (receipts == null) return null;
    if (!await _paidBy(receiptId, handheldId, recentOnly: true)) return null;
    final receipt = await receipts.find(receiptId);
    return receipt != null && receipt.kind == ReceiptKind.sale ? receipt : null;
  }

  /// Ob es eine gemerkte Antwort `ok` auf einen Auftrag `payCash` des
  /// Handgeräts [handheldId] mit der Kennung [receiptId] gibt; mit
  /// [recentOnly] nur eine vom Beginn des vorletzten Geschäftstags an (siehe
  /// [_ownReceipt]).
  Future<bool> _paidBy(
    String receiptId,
    String handheldId, {
    required bool recentOnly,
  }) async {
    DateTime? since;
    if (recentOnly) {
      final days =
          await (_db.select(_db.businessDayRows)
                ..orderBy([(t) => OrderingTerm.desc(t.openedAt)])
                ..limit(2))
              .get();
      since = days.length < 2 ? null : days[1].openedAt;
    }
    final rows = await (_db.select(_db.handheldCommandRows)..where(
          (t) =>
              t.handheldId.equals(handheldId) &
              t.kind.equals(PayCash.wireKind),
        ))
        .get();
    return rows.any((row) {
      if (since != null && row.at.isBefore(since)) return false;
      final answer = RemoteAnswer.fromJson(
        jsonDecode(row.answerJson) as Map<String, dynamic>,
      );
      return answer.ok && answer.data['receiptId'] == receiptId;
    });
  }

  /// [_paidAnswer]; jeder Fehler darin gilt als unerwarteter Fehler
  /// ([_AfterReceiptError]): Der Bon steht schon (in der Transaktion), eine
  /// Absage wie `closed` darf dann nicht als Antwort gespeichert werden. So
  /// wird die Antwort `failed`, und alles rollt zurück.
  Future<RemoteAnswer> _answerAfterReceipt(Receipt receipt) async {
    try {
      return await _paidAnswer(receipt);
    } catch (e, stack) {
      Error.throwWithStackTrace(_AfterReceiptError(e), stack);
    }
  }

  /// Die Antwort auf eine gelungene Zahlung mit dem Bon [receipt].
  Future<RemoteAnswer> _paidAnswer(Receipt receipt) async {
    final cash = receipt.cashPayment!;
    final orderId = receipt.orderId;
    final order = orderId == null ? null : await _orders.find(orderId);
    final plan = await _receiptPlan?.call(receipt) ?? const {};
    // Die Angaben zum Beleg zuerst: Die Beträge des Bons überschreibt nichts.
    return RemoteAnswer.ok({
      ...plan,
      'receiptId': receipt.id,
      'number': receipt.number,
      'totalCents': receipt.totalCents,
      'givenCents': cash.givenCents,
      'changeCents': cash.changeCents,
      if (receipt.publicToken != null) 'publicToken': receipt.publicToken,
      'orderOpen':
          order != null && order.state == OrderState.open && order.hasOpen,
    });
  }

  /// Ob [cart] genau die Zeilen [sent] hat: keine fiel weg, Menge, Extras und
  /// Gang wie geschickt, und jede Gruppe der Extras ist nach der Speisekarte
  /// erfüllt.
  static bool _matches(Cart cart, List<RemoteLine> sent, Catalog catalog) {
    if (cart.lines.length != sent.length) return false;
    for (var i = 0; i < sent.length; i++) {
      final l = cart.lines[i];
      final s = sent[i];
      if (l.item.id != s.itemId ||
          l.quantity != s.quantity ||
          l.course != s.course) {
        return false;
      }
      final ids = [for (final o in l.options) o.id];
      if (ids.length != s.optionIds.length) return false;
      for (var j = 0; j < ids.length; j++) {
        if (ids[j] != s.optionIds[j]) return false;
      }
      if (ids.toSet().length != ids.length) return false;
      for (final g
          in catalog.templateOf(l.item)?.groups ?? const <ModifierGroup>[]) {
        final n = g.options.where((o) => ids.contains(o.id)).length;
        if (n < g.min || (g.max != null && n > g.max!)) return false;
      }
    }
    return true;
  }

  /// Die Kennung der offenen Bestellung am Tisch [number], null ohne.
  Future<String?> _openAtTable(int number) async =>
      (await (_db.select(_db.orderRows)
                ..where(
                  (t) =>
                      t.kind.equals(OrderKind.table.wire) &
                      t.state.equals(OrderState.open.wire) &
                      t.number.equals(number),
                )
                ..limit(1))
              .getSingleOrNull())
          ?.id;

  /// Die Bestellung [orderId], wenn [_Context.me] sie ändern darf; sonst die
  /// Absage: zu Ende oder unbekannt `closed`, gesperrt `locked`, nicht die
  /// eigene `notYours`.
  Future<(Order?, RemoteAnswer?)> _changeable(
    String orderId,
    _Context ctx,
  ) async {
    final order = await _orders.find(orderId);
    if (order == null || order.state != OrderState.open) return (null, _closed);
    if (order.isLocked) return (null, _locked);
    if (!ctx.mayOpen(order.ownerId)) return (null, _notYours(order));
    return (order, null);
  }

  static RemoteAnswer _notYours(Order order) =>
      RemoteAnswer.refused(Refusal.notYours, {'ownerName': order.ownerName});

  /// Die letzte Übergabe an die jetzt zuständige Person von [order]: der
  /// letzte Eintrag `handed_over`, wenn er an sie ging; ohne solchen Eintrag
  /// die Merkliste, wenn sie an sie ging. Sonst null (die Bestellung hat
  /// sich seither geändert).
  Future<_HandOver?> _lastHandOver(Order order) async {
    final events = await _orders.events(order.id);
    for (final e in events.reversed) {
      if (e.kind != OrderEventKind.handedOver) continue;
      final d = e.details;
      final fromId = d['fromId'], fromName = d['fromName'], toId = d['toId'];
      if (toId != order.ownerId || fromId is! String || fromName is! String) {
        return null;
      }
      return (
        by: e.staffId,
        fromId: fromId,
        fromName: fromName,
        toId: order.ownerId,
      );
    }
    final memo = _handedBy[order.id];
    return memo != null && memo.toId == order.ownerId ? memo : null;
  }
}

/// Ein Fehler nach dem Schreiben eines Bons: Er fällt durch jede Absage von
/// `_execute` hindurch bis zu `failed` in `run`.
class _AfterReceiptError implements Exception {
  const _AfterReceiptError(this.cause);

  final Object cause;

  @override
  String toString() => 'Fehler nach dem Bon: $cause';
}

/// Eine Übergabe: [by] hat von [fromId] an [toId] übergeben.
typedef _HandOver = ({String by, String fromId, String fromName, String toId});

class _Context {
  _Context({
    required this.settings,
    required this.me,
    required List<Staff> people,
    required this.kitchenOn,
  }) : staffIds = {for (final p in people) p.id};

  final RegisterSettings settings;
  final Staff me;
  final Set<String> staffIds;
  final bool kitchenOn;

  bool mayOpen(String ownerId) => canOpenOrder(
    access: settings.tableAccess,
    staff: me,
    ownerId: ownerId,
    staffIds: staffIds,
  );
}
