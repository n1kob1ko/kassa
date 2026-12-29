// Nachrichten zum Senden (Teil C2): ein Eintrag der Liste "noch zu senden"
// wird beim Senden aus den Tabellen gelesen und in die Form gebracht, die der
// Server erwartet. Das Gegenstück auf dem Server ist `push_schema.ts`; beide
// prüfen sich an `shared/fixtures/sync/push_request_v3.json` (Bon `v: 3`).
// Ab 1.13.0 geht ein Bon aus einer Bestellung als `v: 4`
// (`push_request_v4.json`), das Protokoll der Bestellungen flach als
// `order_event` (`order_events.json`).
// Firmenkunden (`customer`), Empfänger der Rechnung (`recipient`) und die
// Belegerteilung (`delivery`) gehen flach hinaus, ihre Felder stehen neben
// `seq` und `kind`.
// `push_request.json` ist das Paket von 1.10.0 (Bon `v: 1`),
// `push_request_v2.json` das von 1.11.0 (Bon `v: 2`); der Server nimmt beide
// weiter an.

import 'dart:convert';

import 'package:drift/drift.dart';

import '../data/database.dart';
import '../data/outbox_repository.dart';
import '../domain/receipt.dart' show ReceiptKind, isTestChainMode;

/// Was der Server zu einem Eintrag sagt.
enum PushStatus { accepted, duplicate, rejected, error }

class PushResult {
  const PushResult({required this.seq, required this.status, this.reason});

  /// Wirft [FormatException], wenn `seq` oder `status` fehlen oder nicht
  /// passen. Ein unbekannter Zustand zählt als `error` (später wieder).
  factory PushResult.fromJson(Object? json) {
    if (json is! Map<String, dynamic>) {
      throw const FormatException('Ergebnis ist kein Objekt');
    }
    final seq = json['seq'];
    final status = json['status'];
    final reason = json['reason'];
    if (seq is! int) throw const FormatException('Feld fehlt: seq');
    if (status is! String) throw const FormatException('Feld fehlt: status');
    if (reason != null && reason is! String) {
      throw const FormatException('Feld hat die falsche Art: reason');
    }
    return PushResult(
      seq: seq,
      status: PushStatus.values.asNameMap()[status] ?? PushStatus.error,
      reason: reason as String?,
    );
  }

  final int seq;
  final PushStatus status;

  /// Bei `rejected`: `conflict`, `invalid`, `unknown_item` oder
  /// `unknown_category` (1.22.0).
  final String? reason;
}

/// ISO 8601 in UTC mit Millisekunden: `2026-11-19T08:00:00.000Z`.
String _iso(DateTime t) => DateTime.fromMillisecondsSinceEpoch(
  t.millisecondsSinceEpoch,
  isUtc: true,
).toIso8601String();

String? _isoOrNull(DateTime? t) => t == null ? null : _iso(t);

/// Baut die Einträge der Anfrage an `POST /api/device/sync/push`.
class PushPayloads {
  PushPayloads(this._db);

  final KassaDatabase _db;

  /// Der Eintrag [e] in der Form der Nachrichtenformen, `seq` ist `e.id`.
  /// `null`, wenn es die Sache nicht mehr gibt.
  Future<Map<String, Object?>?> build(OutboxEntry e) async {
    final Map<String, Object?>? body = switch (e.kind) {
      'rksv_certificate' => await _certificate(e.ref),
      'rksv_chain' => await _chain(e.ref),
      'day' => await _day(e.ref),
      'cash_movement' => await _movement(e.ref),
      'receipt' => await _receipt(e.ref),
      'item_change' => _itemChange(e),
      'item_create' => await _itemCreate(e),
      'category_create' => await _categoryCreate(e),
      'category_change' => _categoryChange(e),
      'report' => await _report(e.ref),
      'customer' => await _customer(e.ref),
      'recipient' => await _recipient(e.ref),
      'delivery' => await _delivery(e.ref),
      'order_event' => await _orderEvent(e.ref),
      _ => throw ArgumentError.value(e.kind, 'kind', 'Unbekannte Art'),
    };
    if (body == null) return null;
    return {'seq': e.id, 'kind': e.kind, ...body};
  }

  /// Eine Artikel-Änderung trägt Feld, Wert (JSON) und Zeitpunkt selbst.
  Map<String, Object?>? _itemChange(OutboxEntry e) {
    final field = e.field;
    final value = e.value;
    final changedAt = e.changedAt;
    if (field == null || value == null || changedAt == null) return null;
    return {
      'change': {
        'itemId': e.ref,
        'field': field,
        'value': jsonDecode(value),
        'changedAt': _iso(changedAt),
      },
    };
  }

  /// Ein am Tablet angelegter Artikel (1.22.0), mit dem Stand der Zeile beim
  /// Senden. Ohne Zeile oder Zeitpunkt gibt es nichts zu senden. Was sich
  /// danach ändert, geht als `item_change`.
  Future<Map<String, Object?>?> _itemCreate(OutboxEntry e) async {
    final createdAt = e.changedAt;
    final row = await (_db.select(
      _db.itemRows,
    )..where((t) => t.id.equals(e.ref))).getSingleOrNull();
    if (row == null || createdAt == null) return null;
    // Die Kategorie beim Anlegen (seit dem Eintrag gemerkt); eine spätere
    // Verschiebung folgt als item_change. Ältere Einträge ohne Wert: heutige.
    final stored = e.value == null ? null : jsonDecode(e.value!);
    final categoryId = stored is Map && stored['categoryId'] is String
        ? stored['categoryId'] as String
        : row.categoryId;
    return {
      'item': {
        'id': row.id,
        'name': row.name,
        'priceCents': row.priceCents,
        'categoryId': categoryId,
        'taxPercent': row.taxPercent,
        'depositCents': row.depositCents,
        'tags': [
          for (final t in row.tags.split(','))
            if (t.isNotEmpty) t,
        ],
        'position': row.position,
        'createdAt': _iso(createdAt),
      },
    };
  }

  /// Eine am Tablet angelegte Kategorie (1.22.0), wie [_itemCreate].
  Future<Map<String, Object?>?> _categoryCreate(OutboxEntry e) async {
    final createdAt = e.changedAt;
    final row = await (_db.select(
      _db.categoryRows,
    )..where((t) => t.id.equals(e.ref))).getSingleOrNull();
    if (row == null || createdAt == null) return null;
    return {
      'category': {
        'id': row.id,
        'name': row.name,
        'position': row.position,
        'createdAt': _iso(createdAt),
      },
    };
  }

  /// Eine Änderung an einer Kategorie, wie [_itemChange].
  Map<String, Object?>? _categoryChange(OutboxEntry e) {
    final field = e.field;
    final value = e.value;
    final changedAt = e.changedAt;
    if (field == null || value == null || changedAt == null) return null;
    return {
      'change': {
        'categoryId': e.ref,
        'field': field,
        'value': jsonDecode(value),
        'changedAt': _iso(changedAt),
      },
    };
  }

  /// Ein Firmenkunde (Spec 5.3), flach neben `seq` und `kind`. `lastUsedAt`
  /// bleibt am Tablet.
  Future<Map<String, Object?>?> _customer(String id) async {
    final row = await (_db.select(
      _db.customerRows,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row == null) return null;
    return {
      'id': row.id,
      'name': row.name,
      'addressLine1': row.addressLine1,
      'addressLine2': row.addressLine2,
      'vatId': row.vatId,
      'archived': row.archived,
      'updatedAt': _iso(row.updatedAt),
    };
  }

  /// Eine Fassung des Empfängers der Rechnung, flach neben `seq` und `kind`.
  /// [ref] ist `<Bon>/<Fassung>`; passt er nicht, gibt es nichts zu senden.
  Future<Map<String, Object?>?> _recipient(String ref) async {
    final slash = ref.lastIndexOf('/');
    if (slash < 0) return null;
    final receiptId = ref.substring(0, slash);
    final version = int.tryParse(ref.substring(slash + 1));
    if (version == null) return null;
    final row =
        await (_db.select(_db.receiptRecipientRows)..where(
              (t) => t.receiptId.equals(receiptId) & t.version.equals(version),
            ))
            .getSingleOrNull();
    if (row == null) return null;
    return {
      'receiptId': row.receiptId,
      'version': row.version,
      'customerId': row.customerId,
      'name': row.name,
      'addressLine1': row.addressLine1,
      'addressLine2': row.addressLine2,
      'vatId': row.vatId,
      'createdAt': _iso(row.createdAt),
      'staffId': row.staffId,
      'staffName': row.staffName,
    };
  }

  /// Wie der Beleg zu einem Bon erteilt wurde, flach neben `seq` und `kind`:
  /// `receiptId`, `deliveryKind` (`printed` oder `digital`) und `at`. [ref]
  /// ist `<Bon>/<Art>`; passt er nicht, gibt es nichts zu senden.
  Future<Map<String, Object?>?> _delivery(String ref) async {
    final slash = ref.lastIndexOf('/');
    if (slash < 0) return null;
    final receiptId = ref.substring(0, slash);
    final kind = ref.substring(slash + 1);
    final row =
        await (_db.select(_db.receiptDeliveryRows)..where(
              (t) => t.receiptId.equals(receiptId) & t.kind.equals(kind),
            ))
            .getSingleOrNull();
    if (row == null) return null;
    return {
      'receiptId': row.receiptId,
      'deliveryKind': row.kind,
      'at': _iso(row.at),
    };
  }

  /// Höchstens so groß dürfen die Einzelheiten eines Eintrags im Protokoll
  /// sein (Länge des JSON in Byte, UTF-8), wie am Server
  /// (`MAX_DETAILS_BYTES` in `push_order_event.ts`).
  static const maxOrderEventDetailsBytes = 64 * 1024;

  /// Ein Eintrag im Protokoll einer Bestellung (Stufe 2), flach neben `seq`
  /// und `kind`: `orderId`, `eventSeq`, `at`, `businessDayId`, `staffId`,
  /// `staffName`, `event` und `details`. [ref] ist `<Bestellung>/<seq>`.
  /// Ein Eintrag im Protokoll wird nie gelöscht: fehlt er, passt [ref] nicht
  /// oder sind die Einzelheiten zu groß, wirft es [StateError]. Der Abgleich
  /// markiert den Eintrag dann am Tablet als abgelehnt, statt ihn still
  /// wegzuwerfen.
  Future<Map<String, Object?>?> _orderEvent(String ref) async {
    final slash = ref.lastIndexOf('/');
    final seq = slash < 0 ? null : int.tryParse(ref.substring(slash + 1));
    if (seq == null) throw StateError('order_event: ref passt nicht');
    final orderId = ref.substring(0, slash);
    final row =
        await (_db.select(_db.orderEventRows)
              ..where((t) => t.orderId.equals(orderId) & t.seq.equals(seq)))
            .getSingleOrNull();
    if (row == null) throw StateError('order_event: Eintrag fehlt');
    final details = jsonDecode(row.detailsJson);
    if (details is! Map<String, dynamic>) {
      throw StateError('order_event: Einzelheiten sind kein Objekt');
    }
    if (utf8.encode(jsonEncode(details)).length > maxOrderEventDetailsBytes) {
      throw StateError('order_event: Einzelheiten über 64 KB');
    }
    return {
      'orderId': row.orderId,
      'eventSeq': row.seq,
      'at': _iso(row.at),
      'businessDayId': row.businessDayId,
      'staffId': row.staffId,
      'staffName': row.staffName,
      'event': row.kind,
      'details': details,
    };
  }

  /// Der Server verlangt Android-Version und Gerätemodell als Text; fehlen sie
  /// am Tablet, geht `unbekannt` hinaus.
  Future<Map<String, Object?>?> _report(String id) async {
    final row = await (_db.select(
      _db.reportRows,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row == null) return null;
    final isError = row.kind == 'error';
    final content = jsonDecode(row.content);
    return {
      'report': {
        'id': row.id,
        'kind': row.kind,
        'at': _iso(row.at),
        'appVersion': row.appVersion,
        'androidVersion': row.androidVersion ?? 'unbekannt',
        'deviceModel': row.deviceModel ?? 'unbekannt',
        'count': row.count,
        'error': isError ? content : null,
        'devices': isError ? null : content,
      },
    };
  }

  Future<Map<String, Object?>?> _certificate(String serialHex) async {
    final row = await (_db.select(
      _db.rksvCertificateRows,
    )..where((t) => t.serialHex.equals(serialHex))).getSingleOrNull();
    if (row == null) return null;
    return {
      'certificate': {
        'serialHex': row.serialHex,
        'certificate': base64.encode(row.certificate),
        'issuers': (jsonDecode(row.issuers) as List).cast<String>(),
      },
    };
  }

  Future<Map<String, Object?>?> _chain(String ref) async {
    final number = int.tryParse(ref);
    if (number == null) return null;
    final row = await (_db.select(
      _db.rksvChainRows,
    )..where((t) => t.chain.equals(number))).getSingleOrNull();
    if (row == null) return null;
    return {
      'chain': {
        'chain': row.chain,
        'mode': row.mode,
        'cashBoxId': row.cashBoxId,
        'zdaId': row.zdaId,
        'certSerial': row.certSerial,
        'startedAt': _iso(row.startedAt),
        'endedAt': _isoOrNull(row.endedAt),
      },
    };
  }

  Future<Map<String, Object?>?> _day(String id) async {
    final row = await (_db.select(
      _db.businessDayRows,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row == null) return null;
    return {
      'day': {
        'id': row.id,
        'openedAt': _iso(row.openedAt),
        'closedAt': _isoOrNull(row.closedAt),
        // Der Server verlangt eine Zahl. Solange das Wechselgeld nicht
        // bekannt ist, geht 0 hinaus; ein späterer Stand des Tages ersetzt es.
        'openingFloatCents': row.openingFloatCents ?? 0,
        'countedCents': row.countedCents,
        'leftInDrawerCents': row.leftInDrawerCents,
        'expectedCents': row.expectedCents,
        'differenceCents': row.differenceCents,
        'closedByName': row.closedByName,
      },
    };
  }

  Future<Map<String, Object?>?> _movement(String id) async {
    final row = await (_db.select(
      _db.cashMovementRows,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row == null) return null;
    return {
      'movement': {
        'id': row.id,
        'businessDayId': row.businessDayId,
        'kind': row.kind,
        'amountCents': row.amountCents,
        'reason': row.reason,
        'createdAt': _iso(row.createdAt),
        'staffId': row.staffId,
        'staffName': row.staffName,
      },
    };
  }

  Future<Map<String, Object?>?> _receipt(String id) async {
    final row = await (_db.select(
      _db.receiptRows,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row == null) return null;

    final lines =
        await (_db.select(_db.receiptLineRows)
              ..where((t) => t.receiptId.equals(id))
              ..orderBy([(t) => OrderingTerm.asc(t.position)]))
            .get();
    final options =
        await (_db.select(_db.receiptLineOptionRows)
              ..where((t) => t.receiptId.equals(id))
              ..orderBy([
                (t) => OrderingTerm.asc(t.linePosition),
                (t) => OrderingTerm.asc(t.position),
              ]))
            .get();
    final payments =
        await (_db.select(_db.paymentRows)
              ..where((t) => t.receiptId.equals(id))
              ..orderBy([(t) => OrderingTerm.asc(t.position)]))
            .get();
    final stamp = await (_db.select(_db.rksvEntryRows).join([
      innerJoin(
        _db.rksvChainRows,
        _db.rksvChainRows.chain.equalsExp(_db.rksvEntryRows.chain),
      ),
    ])..where(_db.rksvEntryRows.receiptId.equals(id))).getSingleOrNull();
    final entry = stamp?.readTable(_db.rksvEntryRows);
    final chain = stamp?.readTable(_db.rksvChainRows);
    // Die verkauften Gutscheine stehen beim Verkauf; ein Storno zeigt die
    // seines Verkaufs mit negativem Wert.
    final isVoid = row.kind == ReceiptKind.voided.name;
    final saleId = isVoid ? row.voidsReceiptId : row.id;
    final sold = saleId == null
        ? const <VoucherRow>[]
        : await (_db.select(_db.voucherRows)
                ..where(
                  (t) =>
                      t.soldReceiptId.equals(saleId) &
                      t.soldLinePosition.isNotNull(),
                )
                ..orderBy([(t) => OrderingTerm.asc(t.soldLinePosition)]))
              .get();

    // Ein Bon aus einer Bestellung geht als `v: 4` (dazu Kennung und Name der
    // Bestellung), jeder andere als `v: 3`, Byte für Byte wie in 1.12.0.
    final orderId = row.orderId;
    final orderName = row.orderName;
    // Der Server verlangt zu `orderId` einen Namen; ohne ihn lehnte er den
    // Bon für immer ab. Der Abgleich markiert ihn dann am Tablet.
    if (orderId != null && (orderName == null || orderName.isEmpty)) {
      throw StateError('receipt: orderId ohne orderName');
    }
    return {
      'receipt': {
        'v': orderId == null ? 3 : 4,
        'id': row.id,
        'number': row.number,
        'createdAt': _iso(row.createdAt),
        'staffId': row.staffId,
        'staffName': row.staffName,
        'businessDayId': row.businessDayId,
        'kind': row.kind,
        'voidsReceiptId': row.voidsReceiptId,
        'goodsCents': row.goodsCents,
        'depositCents': row.depositCents,
        'totalCents': row.totalCents,
        // Ein Bon zählt nur als echt, wenn er in einer Kette mit `live`
        // steht. Ohne Signatur und in einer Probe-Kette ist er ein Testbon.
        'test': isTestChainMode(chain?.mode),
        'tipCents': row.tipCents,
        'discountCents': row.discountCents,
        'discount': row.discountReason == null
            ? null
            : _discount(
                row.discountPercent,
                row.discountAmountCents,
                row.discountReason!,
              ),
        'publicToken': row.publicToken,
        if (orderId != null) ...{'orderId': orderId, 'orderName': orderName},
        'lines': [
          for (final l in lines)
            {
              'position': l.position,
              'itemId': l.itemId,
              'name': l.name,
              'info': l.info,
              'unitPriceCents': l.unitPriceCents,
              'quantity': l.quantity,
              'unitDepositCents': l.unitDepositCents,
              'gross': {
                '20': l.gross20Cents,
                '10': l.gross10Cents,
                '13': l.gross13Cents,
                '0': l.gross0Cents,
                '19': l.gross19Cents,
              },
              'options': [
                for (final o in options)
                  if (o.linePosition == l.position)
                    {
                      'groupName': o.groupName,
                      'optionName': o.optionName,
                      'surchargeCents': o.surchargeCents,
                    },
              ],
              'discountCents': l.discountCents,
              'discount': l.ownDiscountReason == null
                  ? null
                  : _discount(
                      l.ownDiscountPercent,
                      l.ownDiscountCents,
                      l.ownDiscountReason!,
                    ),
            },
        ],
        'vouchers': [
          for (final v in sold)
            {
              'id': v.id,
              'code': v.code,
              'valueCents': isVoid ? -v.valueCents : v.valueCents,
              'linePosition': v.soldLinePosition,
            },
        ],
        'payments': [
          for (final p in payments)
            {
              'position': p.position,
              'kind': p.kind,
              'amountCents': p.amountCents,
              'givenCents': p.givenCents,
              'changeCents': p.changeCents,
              'tipCents': p.tipCents,
              'tipStaffId': p.tipStaffId,
              'tipStaffName': p.tipStaffName,
              'provider': p.provider,
              'providerTxCode': p.providerTxCode,
              'cardScheme': p.cardScheme,
              'cardLast4': p.cardLast4,
              'voucherId': p.voucherId,
              'voucherCode': p.voucherCode,
              'voucherBalanceAfterCents': p.voucherBalanceAfterCents,
            },
        ],
        'rksv': entry == null
            ? null
            : {
                'chain': entry.chain,
                'position': entry.position,
                'jws': entry.jws,
                'damaged': entry.damaged,
                'certSerial': entry.certSerial,
              },
      },
    };
  }

  /// Ein Rabatt im Abgleich: Prozent oder `null` bei festem Betrag, Betrag
  /// in Cent und Grund. Ohne Grund gibt es keinen Rabatt (dann `null`).
  static Map<String, Object?> _discount(
    int? percent,
    int amountCents,
    String reason,
  ) => {'percent': percent, 'amountCents': amountCents, 'reason': reason};
}
