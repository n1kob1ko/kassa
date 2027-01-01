// SQLite-Datenbank der Kassa (drift). Enthält Katalog, Mitarbeiter und
// Einstellungen, Bons und Geschäftstage und das Protokoll der Signatur (RKSV).

import 'dart:convert';

import 'package:drift/drift.dart';

part 'database.g.dart';

/// Genau eine Zeile (id = 1): der Name des Betriebs.
class BusinessRows extends Table {
  @override
  String get tableName => 'business';

  IntColumn get id => integer()();
  TextColumn get name => text()();

  /// Anschrift für den Bon, Zeilen durch `\n` getrennt.
  TextColumn get addressLines => text().withDefault(const Constant(''))();
  TextColumn get vatId => text().nullable()();
  TextColumn get receiptFooter => text().nullable()();

  /// Das Logo vom Server: Kennung der Datei, Pfad auf dem Tablet und die
  /// Farbe als Platzhalter.
  TextColumn get logoFileId => text().nullable()();
  TextColumn get logoPath => text().nullable()();
  TextColumn get logoColor => text().nullable()();

  /// Das Angebot des Betriebs, vom Anbieter in der Verwaltung festgelegt
  /// (`imbiss`, `restaurant`); `null`, solange keines festgelegt ist oder die
  /// Kassa nie gekoppelt war. Ab Version 16.
  TextColumn get plan => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class CategoryRows extends Table {
  @override
  String get tableName => 'categories';

  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get position => integer()();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();

  /// 1.22.0: `menu` aus der Speisekarten-Datei, `kassa` am Tablet angelegt.
  /// Was am Tablet angelegt wurde, legt die Datei nie still.
  TextColumn get origin => text().withDefault(const Constant('menu'))();

  @override
  Set<Column> get primaryKey => {id};
}

class ItemRows extends Table {
  @override
  String get tableName => 'items';

  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get priceCents => integer()();
  TextColumn get categoryId => text().references(CategoryRows, #id)();
  IntColumn get taxPercent => integer()();
  IntColumn get depositCents => integer().withDefault(const Constant(0))();

  /// Namen der Kennzeichen, durch Komma getrennt.
  TextColumn get tags => text().withDefault(const Constant(''))();
  TextColumn get info => text().nullable()();

  /// Bewusst ohne Fremdschlüssel: stillgelegte Artikel dürfen auf eine
  /// Vorlage zeigen, die es in der neuen Datei nicht mehr gibt.
  TextColumn get templateId => text().nullable()();
  BoolColumn get favorite => boolean().withDefault(const Constant(false))();
  BoolColumn get inSale => boolean().withDefault(const Constant(true))();
  TextColumn get photoPath => text().nullable()();

  /// Das Foto vom Server: Kennung der Datei und Farbe als Platzhalter.
  TextColumn get photoFileId => text().nullable()();
  TextColumn get photoColor => text().nullable()();
  IntColumn get position => integer()();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();

  /// Stufe 3b: die Buchstaben der Allergene, sortiert mit Komma. Kein Wert
  /// heißt nicht erfasst, `''` heißt keine.
  TextColumn get allergens => text().nullable()();

  /// 1.22.0: wie [CategoryRows.origin].
  TextColumn get origin => text().withDefault(const Constant('menu'))();

  @override
  Set<Column> get primaryKey => {id};
}

class ModifierTemplateRows extends Table {
  @override
  String get tableName => 'modifier_templates';

  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get position => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

class ModifierGroupRows extends Table {
  @override
  String get tableName => 'modifier_groups';

  TextColumn get id => text()();
  TextColumn get templateId => text().references(ModifierTemplateRows, #id)();
  TextColumn get name => text()();
  IntColumn get minCount => integer()();

  /// `null` heißt ohne Grenze.
  IntColumn get maxCount => integer().nullable()();
  IntColumn get position => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

class ModifierOptionRows extends Table {
  @override
  String get tableName => 'modifier_options';

  TextColumn get id => text()();
  TextColumn get groupId => text().references(ModifierGroupRows, #id)();
  TextColumn get name => text()();
  IntColumn get surchargeCents => integer().withDefault(const Constant(0))();
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
  IntColumn get taxPercent => integer().nullable()();
  IntColumn get depositCents => integer().nullable()();
  IntColumn get position => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

class StaffRows extends Table {
  @override
  String get tableName => 'staff';

  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get role => text()();
  TextColumn get pinSalt => text()();
  TextColumn get pinHash => text()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Genau eine Zeile (id = 1): Einstellungen und Entwurf des offenen Bons.
class SettingsRows extends Table {
  @override
  String get tableName => 'settings';

  IntColumn get id => integer()();
  BoolColumn get cashDrawerEnabled =>
      boolean().withDefault(const Constant(true))();
  BoolColumn get showImages => boolean().withDefault(const Constant(false))();
  TextColumn get themeMode => text().withDefault(const Constant('system'))();
  BoolColumn get voidRequiresChef =>
      boolean().withDefault(const Constant(false))();
  TextColumn get receiptDraft => text().nullable()();

  /// `none`, `network`, `usb` oder `bluetooth`.
  TextColumn get printerKind => text().withDefault(const Constant('none'))();
  TextColumn get printerAddress => text().nullable()();
  TextColumn get printerName => text().nullable()();
  IntColumn get printerColumns => integer().withDefault(const Constant(48))();

  /// Den QR-Code als Bild drucken statt mit dem QR-Befehl des Druckers.
  BoolColumn get printerQrAsImage =>
      boolean().withDefault(const Constant(false))();

  /// Kürzel der Sprache der Oberfläche (`de`, `en`, `zh`, `tr`, `ar`).
  TextColumn get language => text().withDefault(const Constant('de'))();

  /// `off`, `receiptPrinter` oder `kitchenPrinter`.
  TextColumn get kitchenMode => text().withDefault(const Constant('off'))();
  TextColumn get kitchenLanguage => text().withDefault(const Constant('de'))();

  /// `none`, `network`, `usb` oder `bluetooth`.
  TextColumn get kitchenPrinterKind =>
      text().withDefault(const Constant('none'))();
  TextColumn get kitchenPrinterAddress => text().nullable()();
  TextColumn get kitchenPrinterName => text().nullable()();
  IntColumn get kitchenPrinterColumns =>
      integer().withDefault(const Constant(48))();

  /// Kategorie-Kennungen, deren Artikel nicht auf den Küchenbon kommen, als
  /// JSON-Liste von Texten.
  TextColumn get kitchenSkipCategories =>
      text().withDefault(const Constant('[]'))();

  /// Die vier Schalter von "Zahlen": Teil bar, Rest Karte; Trinkgeld bei
  /// Kartenzahlung; wer Rabatt geben und wer einen freien Betrag bonieren
  /// darf (`off`, `all` oder `chefOnly`, siehe `FeatureAccess`).
  BoolColumn get splitPayment => boolean().withDefault(const Constant(false))();
  BoolColumn get cardTip => boolean().withDefault(const Constant(false))();
  TextColumn get discountAccess => text().withDefault(const Constant('off'))();
  TextColumn get openAmountAccess =>
      text().withDefault(const Constant('off'))();

  /// Die vier Schalter von Stufe 1b: wer Pfand zurückgeben darf (wie
  /// [discountAccess]), Gutschein, Rechnung an Firma, und wie der Kunde
  /// seinen Beleg bekommt (`alwaysPrint`, `printAndDigital` oder
  /// `digitalOnRequest`, siehe `ReceiptMode`).
  TextColumn get depositReturnAccess =>
      text().withDefault(const Constant('off'))();
  BoolColumn get voucher => boolean().withDefault(const Constant(false))();
  BoolColumn get invoice => boolean().withDefault(const Constant(false))();
  TextColumn get receiptMode =>
      text().withDefault(const Constant('alwaysPrint'))();

  /// Stufe 2: Art der Kassa (`imbiss` oder `restaurant`, siehe
  /// `RegisterKind`), Zahl der Tische (1 bis 99) und ob nur der Chef eine
  /// bestellte Zeile stornieren darf.
  TextColumn get registerKind => text().withDefault(const Constant('imbiss'))();
  IntColumn get tableCount => integer().withDefault(const Constant(12))();
  BoolColumn get orderCancelChefOnly =>
      boolean().withDefault(const Constant(false))();

  /// Stufe 3a: die weiteren Stationen als JSON-Liste (höchstens 3), welche
  /// Kategorie zu welcher Station gehört als JSON-Objekt, und ob es Gänge
  /// gibt.
  TextColumn get stations => text().withDefault(const Constant('[]'))();
  TextColumn get categoryStations => text().withDefault(const Constant('{}'))();
  BoolColumn get courses => boolean().withDefault(const Constant(false))();

  /// Stufe 3b: die Räume als JSON-Liste (`encodeRooms` in `domain/room.dart`).
  TextColumn get rooms => text().withDefault(const Constant('[]'))();

  /// Stufe 4a: wer einen besetzten Tisch öffnen darf (`all` oder `own`,
  /// siehe `TableAccess`), ob die Kassa nach dem Bonieren abmeldet und ob
  /// Trinkgeld über Karte bar ausgezahlt wird.
  TextColumn get tableAccess => text().withDefault(const Constant('all'))();
  BoolColumn get logoutAfterOrder =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get tipPayoutCash =>
      boolean().withDefault(const Constant(false))();

  /// Stufe 4b-1: die Rolle des Geräts (`register` oder `handheld`, siehe
  /// `DeviceRole`). Am Handgerät: Name und zuletzt bekannte Adresse der
  /// Kassa und die eigene Nummer. Der Schlüssel liegt nicht hier, sondern im
  /// geschützten Speicher.
  TextColumn get deviceRole => text().withDefault(const Constant('register'))();
  TextColumn get registerName => text().nullable()();
  TextColumn get registerAddress => text().nullable()();
  IntColumn get handheldNumber => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Übersetzungen der Artikel-, Kategorie- und Auswahlnamen: `source` ist der
/// Name aus der Speisekarte, `valuesJson` ein JSON-Objekt Kürzel zu Name.
class TranslationRows extends Table {
  @override
  String get tableName => 'translations';

  TextColumn get source => text()();
  TextColumn get valuesJson => text().named('values_json')();

  @override
  Set<Column> get primaryKey => {source};
}

/// Ein Geschäftstag: offen, solange `closedAt` leer ist. Die Felder zum
/// Abschluss füllt der Tagesabschluss. Abgeschlossene Tage sind unveränderlich.
class BusinessDayRows extends Table {
  @override
  String get tableName => 'business_days';

  TextColumn get id => text()();
  DateTimeColumn get openedAt => dateTime()();
  DateTimeColumn get closedAt => dateTime().nullable()();

  /// `null`, solange das Wechselgeld des Tages nicht bekannt ist.
  IntColumn get openingFloatCents => integer().nullable()();
  IntColumn get countedCents => integer().nullable()();
  IntColumn get leftInDrawerCents => integer().nullable()();
  IntColumn get expectedCents => integer().nullable()();
  IntColumn get differenceCents => integer().nullable()();
  TextColumn get closedByName => text().nullable()();

  /// Beim Abschließen geschrieben: wie viele Bestellungen noch offen sind und
  /// ihr offener Betrag. Leer bei Tagen aus 1.12.0 und bei offenen Tagen.
  IntColumn get openOrderCount => integer().nullable()();
  IntColumn get openOrderCents => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Eine Ein- oder Auszahlung an der Geldlade. Unveränderlich.
class CashMovementRows extends Table {
  @override
  String get tableName => 'cash_movements';

  TextColumn get id => text()();
  TextColumn get businessDayId => text().references(BusinessDayRows, #id)();

  /// `deposit` oder `withdrawal`.
  TextColumn get kind => text()();
  IntColumn get amountCents => integer()();

  /// `bank`, `purchase`, `change` oder `other`.
  TextColumn get reason => text()();
  DateTimeColumn get createdAt => dateTime()();
  TextColumn get staffId => text()();
  TextColumn get staffName => text()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Bons sind unveränderlich: Trigger weisen UPDATE und DELETE auf diese und
/// die drei folgenden Tabellen ab. Die Id eines Verkaufs ist seine `saleId`.
class ReceiptRows extends Table {
  @override
  String get tableName => 'receipts';

  TextColumn get id => text()();
  IntColumn get number => integer().unique()();
  DateTimeColumn get createdAt => dateTime()();
  TextColumn get staffId => text()();
  TextColumn get staffName => text()();

  /// Leer bei Sonderbelegen: sie gehören zu keinem Tag.
  TextColumn get businessDayId =>
      text().nullable().references(BusinessDayRows, #id)();

  /// `sale` oder `voided`, bei Sonderbelegen `start`, `month`, `year`,
  /// `zero`, `collective` oder `closing`.
  TextColumn get kind => text()();

  /// Beim Storno-Bon der Bon, den er storniert. Ein eindeutiger Index sorgt
  /// dafür, dass es höchstens einen Storno je Bon gibt.
  TextColumn get voidsReceiptId =>
      text().nullable().references(ReceiptRows, #id)();
  IntColumn get goodsCents => integer()();
  IntColumn get depositCents => integer()();
  IntColumn get totalCents => integer()();

  /// Trinkgeld aller Zahlungen zusammen; nicht in [totalCents].
  IntColumn get tipCents => integer().withDefault(const Constant(0))();

  /// Summe aller Rabatte (der Zeilen und des Bons), positiv.
  IntColumn get discountCents => integer().withDefault(const Constant(0))();

  /// Der Rabatt auf den ganzen Bon: Prozent oder leer bei festem Betrag, der
  /// Betrag in Cent und der Grund.
  IntColumn get discountPercent => integer().nullable()();
  IntColumn get discountAmountCents =>
      integer().withDefault(const Constant(0))();
  TextColumn get discountReason => text().nullable()();

  /// Schlüssel der öffentlichen Seite des Belegs; leer, solange es keine
  /// gibt (bei allen Bons aus 1.11.0).
  TextColumn get publicToken => text().nullable()();

  /// Stufe 2: die Bestellung, aus der der Bon kommt, und ihr Name am Bon
  /// ("Tisch 5", "Theke 3"). Leer bei jedem anderen Bon, auch bei allen aus
  /// 1.12.0.
  TextColumn get orderId => text().nullable()();
  TextColumn get orderName => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class ReceiptLineRows extends Table {
  @override
  String get tableName => 'receipt_lines';

  TextColumn get receiptId => text().references(ReceiptRows, #id)();
  IntColumn get position => integer()();
  TextColumn get itemId => text()();
  TextColumn get name => text()();
  TextColumn get info => text().nullable()();

  /// Einzelpreis inklusive Aufpreisen der Optionen.
  IntColumn get unitPriceCents => integer()();
  IntColumn get quantity => integer()();
  IntColumn get unitDepositCents => integer()();

  /// Brutto-Warenwert der Zeile je Steuersatz (ohne Pfand).
  IntColumn get gross20Cents => integer().withDefault(const Constant(0))();
  IntColumn get gross10Cents => integer().withDefault(const Constant(0))();
  IntColumn get gross13Cents => integer().withDefault(const Constant(0))();
  IntColumn get gross0Cents => integer().withDefault(const Constant(0))();
  IntColumn get gross19Cents => integer().withDefault(const Constant(0))();

  /// Gesamter Rabatt der Zeile in Cent: der eigene plus ihr Anteil am Rabatt
  /// des Bons. Die Beträge je Steuersatz oben stehen schon nach Rabatt.
  IntColumn get discountCents => integer().withDefault(const Constant(0))();

  /// Der eigene Rabatt der Zeile: Prozent oder leer bei festem Betrag, der
  /// Betrag in Cent und der Grund.
  IntColumn get ownDiscountPercent => integer().nullable()();
  IntColumn get ownDiscountCents => integer().withDefault(const Constant(0))();
  TextColumn get ownDiscountReason => text().nullable()();

  @override
  Set<Column> get primaryKey => {receiptId, position};
}

class ReceiptLineOptionRows extends Table {
  @override
  String get tableName => 'receipt_line_options';

  TextColumn get receiptId => text()();
  IntColumn get linePosition => integer()();
  IntColumn get position => integer()();
  TextColumn get groupName => text()();
  TextColumn get optionName => text()();
  IntColumn get surchargeCents => integer()();

  @override
  Set<Column> get primaryKey => {receiptId, linePosition, position};

  @override
  List<String> get customConstraints => [
    'FOREIGN KEY (receipt_id, line_position) REFERENCES receipt_lines (receipt_id, position)',
  ];
}

class PaymentRows extends Table {
  @override
  String get tableName => 'payments';

  TextColumn get receiptId => text().references(ReceiptRows, #id)();

  /// Stelle der Zahlung im Bon, ab 0.
  IntColumn get position => integer().withDefault(const Constant(0))();

  /// `cash`, `card` oder `voucher`.
  TextColumn get kind => text()();
  IntColumn get amountCents => integer()();
  IntColumn get givenCents => integer()();
  IntColumn get changeCents => integer()();

  /// Nur bei Kartenzahlung gefüllt.
  TextColumn get provider => text().nullable()();
  TextColumn get providerTxCode => text().nullable()();
  TextColumn get cardScheme => text().nullable()();
  TextColumn get cardLast4 => text().nullable()();

  /// Trinkgeld dieser Zahlung (nur bei Karte), nicht in [amountCents]. Für wen
  /// es ist: Id und Name, leer ohne Trinkgeld.
  IntColumn get tipCents => integer().withDefault(const Constant(0))();
  TextColumn get tipStaffId => text().nullable()();
  TextColumn get tipStaffName => text().nullable()();

  /// Nur bei Zahlung mit Gutschein: welcher Gutschein (Kennung und Code)
  /// und sein Guthaben nach dieser Zahlung.
  TextColumn get voucherId => text().nullable()();
  TextColumn get voucherCode => text().nullable()();
  IntColumn get voucherBalanceAfterCents => integer().nullable()();

  @override
  Set<Column> get primaryKey => {receiptId, position};
}

/// Ein Gutschein. Code und Wert ändern sich nie, gelöscht wird keiner
/// (Trigger). Das Guthaben ergibt sich aus den Bewegungen.
@TableIndex(name: 'vouchers_code', columns: {#code})
class VoucherRows extends Table {
  @override
  String get tableName => 'vouchers';

  TextColumn get id => text()();
  TextColumn get code => text()();
  IntColumn get valueCents => integer()();
  DateTimeColumn get createdAt => dateTime()();

  /// Der Bon und die Zeile, mit denen er verkauft wurde; leer, solange das
  /// Tablet sie nicht kennt.
  TextColumn get soldReceiptId => text().nullable()();
  IntColumn get soldLinePosition => integer().nullable()();
  BoolColumn get isTest => boolean()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Eine Bewegung am Guthaben eines Gutscheins, höchstens eine je Gutschein
/// und Bon. Unveränderlich (Trigger).
class VoucherMovementRows extends Table {
  @override
  String get tableName => 'voucher_movements';

  TextColumn get voucherId => text()();
  TextColumn get receiptId => text()();

  /// `sale`, `redeem`, `void_sale` oder `void_redeem`.
  TextColumn get kind => text()();

  /// Mit Vorzeichen: positiv lädt das Guthaben auf, negativ zieht ab.
  IntColumn get amountCents => integer()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {voucherId, receiptId};
}

/// Ein Firmenkunde für die Rechnung.
class CustomerRows extends Table {
  @override
  String get tableName => 'customers';

  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get addressLine1 => text()();
  TextColumn get addressLine2 => text()();
  TextColumn get vatId => text().nullable()();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get lastUsedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Der Empfänger der Rechnung zu einem Bon, eine Zeile je Fassung (ab 0).
/// Unveränderlich (Trigger): eine Änderung ist eine neue Fassung.
class ReceiptRecipientRows extends Table {
  @override
  String get tableName => 'receipt_recipients';

  TextColumn get receiptId => text()();
  IntColumn get version => integer()();

  /// Der Firmenkunde, aus dem der Empfänger kommt; leer ohne.
  TextColumn get customerId => text().nullable()();
  TextColumn get name => text()();
  TextColumn get addressLine1 => text()();
  TextColumn get addressLine2 => text()();
  TextColumn get vatId => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  TextColumn get staffId => text()();
  TextColumn get staffName => text()();

  @override
  Set<Column> get primaryKey => {receiptId, version};
}

/// Wie der Beleg zu einem Bon erteilt wurde, eine Zeile je Art.
/// Unveränderlich (Trigger).
class ReceiptDeliveryRows extends Table {
  @override
  String get tableName => 'receipt_deliveries';

  TextColumn get receiptId => text()();

  /// `printed` oder `digital`.
  TextColumn get kind => text()();
  DateTimeColumn get at => dateTime()();

  @override
  Set<Column> get primaryKey => {receiptId, kind};
}

/// Eine Kartenzahlung, die gestartet, aber noch nicht als Bon abgeschlossen
/// ist. Bleibt über einen Neustart erhalten, damit kein bezahlter Betrag
/// verloren geht.
class PendingCardPaymentRows extends Table {
  @override
  String get tableName => 'pending_card_payments';

  TextColumn get id => text()();
  TextColumn get cartJson => text()();
  IntColumn get amountCents => integer()();
  TextColumn get staffId => text()();
  TextColumn get staffName => text()();
  DateTimeColumn get startedAt => dateTime()();

  /// `started` oder `unknown`.
  TextColumn get state => text()();

  /// Der Teil, der bar bezahlt wird (0 ohne), und das Trinkgeld der Karte.
  /// [amountCents] ist, was das Terminal bucht: der Rest nach dem Bar-Teil
  /// plus das Trinkgeld.
  IntColumn get cashPartCents => integer().withDefault(const Constant(0))();
  IntColumn get tipCents => integer().withDefault(const Constant(0))();

  /// Stufe 2: die Bestellung, die mit dieser Zahlung bezahlt wird; leer beim
  /// Sofort-Bon.
  TextColumn get orderId => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Genau eine Zeile (id = 1): wie weit der Abgleich mit dem Server ist. Der
/// Geräte-Schlüssel steht hier nicht, er liegt im geschützten Speicher.
class SyncStateRows extends Table {
  @override
  String get tableName => 'sync_state';

  IntColumn get id => integer()();

  /// `null`, solange die Kassa nicht gekoppelt ist.
  TextColumn get registerId => text().nullable()();
  TextColumn get registerName => text().nullable()();
  TextColumn get businessId => text().nullable()();

  /// Die höchste Änderungs-Nummer, die schon eingespielt ist.
  IntColumn get pullCursor => integer().withDefault(const Constant(0))();

  /// Erst wahr, wenn der erste vollständige Abgleich eingespielt ist.
  BoolColumn get initialPullDone =>
      boolean().withDefault(const Constant(false))();
  DateTimeColumn get lastPullAt => dateTime().nullable()();
  TextColumn get lastError => text().nullable()();
  BoolColumn get blocked => boolean().withDefault(const Constant(false))();

  /// Zufällige Kennung dieser Installation, entsteht beim ersten Gebrauch.
  TextColumn get deviceId => text().nullable()();

  /// Wann zuletzt etwas an den Server gesendet wurde.
  DateTimeColumn get lastPushAt => dateTime().nullable()();

  /// Ob "Bilder anzeigen" schon einmal von selbst eingeschaltet wurde (beim
  /// ersten Foto vom Server, siehe `FileSync`). Das geschieht nur ein Mal;
  /// danach gilt, was am Tablet eingestellt wird.
  BoolColumn get photosAutoEnabled =>
      boolean().withDefault(const Constant(false))();

  /// Ob noch nachzuholen ist, was 1.11.0 beim Abholen überlesen hat
  /// (Firmenkunden und Gutscheine). Setzt Schritt 9 bei einer Kassa, die
  /// ihr erstes Laden schon hinter sich hat.
  BoolColumn get catchUpPending =>
      boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Eine Kette der Signatur. Eine beendete Kette (`endedAt` gesetzt) ist
/// unveränderlich, gelöscht wird keine.
class RksvChainRows extends Table {
  @override
  String get tableName => 'rksv_chains';

  IntColumn get chain => integer()();

  /// `probe` oder `live`.
  TextColumn get mode => text()();

  /// Wer die Kette signiert: `probe` (Probe-Signatur auf dem Tablet),
  /// `atrustTest` (Testsystem von A-Trust) oder `atrust`. Siehe `RksvUnit`.
  TextColumn get unit => text().withDefault(const Constant('probe'))();
  TextColumn get cashBoxId => text()();
  TextColumn get zdaId => text()();

  /// Das Zertifikat, mit dem die Kette gerade signiert.
  TextColumn get certSerial =>
      text().references(RksvCertificateRows, #serialHex)();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {chain};
}

/// Zertifikate, mit denen signiert wurde. Unveränderlich.
class RksvCertificateRows extends Table {
  @override
  String get tableName => 'rksv_certificates';

  TextColumn get serialHex => text()();
  BlobColumn get certificate => blob()();

  /// Zertifikate der Aussteller: JSON-Liste aus base64.
  TextColumn get issuers => text().withDefault(const Constant('[]'))();

  @override
  Set<Column> get primaryKey => {serialHex};
}

/// Das Protokoll: ein Eintrag je signiertem Bon. Unveränderlich.
class RksvEntryRows extends Table {
  @override
  String get tableName => 'rksv_entries';

  IntColumn get chain => integer().references(RksvChainRows, #chain)();

  /// Stelle in der Kette, lückenlos ab 1.
  IntColumn get position => integer()();
  TextColumn get receiptId => text().unique().references(ReceiptRows, #id)();

  /// Kompakte JWS-Form.
  TextColumn get jws => text()();

  /// Wahr, wenn die Signatur ausgefallen war.
  BoolColumn get damaged => boolean()();
  TextColumn get certSerial => text()();

  @override
  Set<Column> get primaryKey => {chain, position};
}

/// Genau eine Zeile (id = 1): Stand der Signatur. Die Kassen-Kennung steht in
/// der laufenden Kette, der letzte Monatsbeleg ergibt sich aus ihrem letzten
/// Eintrag. Die Schlüssel liegen im geschützten Speicher, nie hier.
class RksvStateRows extends Table {
  @override
  String get tableName => 'rksv_state';

  IntColumn get id => integer()();

  /// `off`, `probe` oder `live`.
  TextColumn get mode => text().withDefault(const Constant('off'))();

  /// Die laufende Kette, `null` ohne.
  IntColumn get chain => integer().nullable()();
  IntColumn get counterCents => integer().withDefault(const Constant(0))();
  DateTimeColumn get outageSince => dateTime().nullable()();
  TextColumn get outageReason => text().nullable()();

  /// Offene Aufgaben als JSON-Liste.
  TextColumn get tasks => text().withDefault(const Constant('[]'))();
  TextColumn get notice => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Was noch an den Server gesendet werden muss. Bons, Tage, Bewegungen und die
/// Signatur trägt die Datenbank selbst ein (Trigger in
/// `_createOutboxTriggers`), Artikel-Änderungen der `OutboxRepository`. Der
/// Inhalt steht nicht hier, er wird beim Senden aus den Tabellen gelesen.
class OutboxRows extends Table {
  @override
  String get tableName => 'outbox';

  IntColumn get id => integer().autoIncrement()();

  /// `receipt`, `day`, `cash_movement`, `item_change`, `report`,
  /// `rksv_certificate` oder `rksv_chain`.
  TextColumn get kind => text()();

  /// Kennung der Sache (bei Artikel-Änderungen die Artikel-Kennung).
  TextColumn get ref => text()();

  /// Nur bei Artikel-Änderungen: Feld, Wert als JSON und Zeitpunkt.
  TextColumn get field => text().nullable()();
  TextColumn get value => text().nullable()();
  DateTimeColumn get changedAt => dateTime().nullable()();

  /// Zählt hoch, wenn sich die Sache ändert, solange der Eintrag wartet.
  IntColumn get rev => integer().withDefault(const Constant(0))();

  /// `pending` oder `rejected`.
  TextColumn get state => text().withDefault(const Constant('pending'))();
  TextColumn get reason => text().nullable()();
}

/// Berichte (Fehler, Ergebnis von "Geräte testen"), die an den Server gehen.
class ReportRows extends Table {
  @override
  String get tableName => 'reports';

  TextColumn get id => text()();

  /// `error` oder `device_test`.
  TextColumn get kind => text()();
  DateTimeColumn get at => dateTime()();
  TextColumn get appVersion => text()();
  TextColumn get androidVersion => text().nullable()();
  TextColumn get deviceModel => text().nullable()();

  /// Wie oft derselbe Fehler (gleiche `signature`) aufgetreten ist.
  IntColumn get count => integer().withDefault(const Constant(1))();
  TextColumn get signature => text()();

  /// Inhalt als JSON.
  TextColumn get content => text()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Eine Bestellung (Stufe 2): am Tisch oder an der Theke, offen oder beendet.
/// Höchstens eine offene Bestellung je Tisch (eindeutiger Teil-Index
/// `orders_open_table`, siehe `_createStep10Guards`).
class OrderRows extends Table {
  @override
  String get tableName => 'orders';

  TextColumn get id => text()();

  /// `table` oder `counter`.
  TextColumn get kind => text()();

  /// Die Nummer des Tischs oder der Theke.
  IntColumn get number => integer()();

  /// `open` oder `closed`.
  TextColumn get state => text()();
  DateTimeColumn get openedAt => dateTime()();
  TextColumn get openedById => text()();
  TextColumn get openedByName => text()();
  DateTimeColumn get closedAt => dateTime().nullable()();

  /// Der Entwurf der nächsten Runde als JSON; leer ohne.
  TextColumn get draftJson => text().nullable()();

  /// Die Kartenzahlung, die die Bestellung sperrt; leer, solange sie frei ist.
  TextColumn get lockedByPaymentId => text().nullable()();

  /// Ob die letzte Zwischenrechnung noch zum Stand der Bestellung passt.
  BoolColumn get interimCurrent =>
      boolean().withDefault(const Constant(false))();

  /// Die nächste Nummer im Protokoll der Bestellung.
  IntColumn get nextSeq => integer().withDefault(const Constant(1))();

  /// Stufe 3a: der abgerufene Gang; 1, solange kein weiterer abgerufen ist.
  /// Er sinkt nie.
  IntColumn get courseCalled => integer().withDefault(const Constant(1))();

  /// Stufe 4a: die zuständige Person. Am Anfang, wer öffnet; Schritt 13
  /// füllt sie aus `opened_by_id` und `opened_by_name`. Kein Wert liest sich
  /// als die Person, die geöffnet hat.
  TextColumn get ownerId => text().nullable()();
  TextColumn get ownerName => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Eine bestellte Zeile. Schnappschuss, Preis, Pfand und bestellte Menge
/// ändern sich nie (Trigger); `ordered = paid + cancelled + open` mit
/// `open >= 0` prüft die Tabelle selbst.
@TableIndex(name: 'order_lines_order_id', columns: {#orderId})
class OrderLineRows extends Table {
  @override
  String get tableName => 'order_lines';

  TextColumn get id => text()();
  TextColumn get orderId => text()();
  TextColumn get roundId => text()();
  IntColumn get round => integer()();
  IntColumn get position => integer()();
  TextColumn get itemId => text()();

  /// Der Artikel, wie er beim Bestellen war (JSON).
  TextColumn get snapshotJson => text()();
  IntColumn get unitPriceCents => integer()();
  IntColumn get unitDepositCents => integer()();
  BoolColumn get forKitchen => boolean()();
  IntColumn get orderedQuantity => integer()();
  IntColumn get cancelledQuantity => integer().withDefault(const Constant(0))();
  IntColumn get paidQuantity => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();
  TextColumn get staffId => text()();
  TextColumn get staffName => text()();

  /// Stufe 3a: die Station, zu der die Zeile gehört (`kitchen`, ein Schlüssel
  /// aus `stationKeys`, oder leer ohne Zettel), und der Gang (1 bis 9). Beide
  /// ändern sich nie (Trigger `order_lines_no_update_route`).
  TextColumn get station => text().withDefault(const Constant(''))();
  IntColumn get course => integer()
      .withDefault(const Constant(1))
      // ignore: recursive_getters
      .check(course.isBetweenValues(1, 9))();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    'CHECK (cancelled_quantity >= 0 AND paid_quantity >= 0 AND '
        'cancelled_quantity + paid_quantity <= ordered_quantity)',
  ];
}

/// Das Protokoll einer Bestellung: nur anfügen (Trigger). Jeder Eintrag
/// gehört zu einem Kassentag.
@TableIndex(name: 'order_events_business_day_id', columns: {#businessDayId})
class OrderEventRows extends Table {
  @override
  String get tableName => 'order_events';

  TextColumn get orderId => text()();
  IntColumn get seq => integer()();
  DateTimeColumn get at => dateTime()();
  TextColumn get businessDayId => text()();
  TextColumn get staffId => text()();
  TextColumn get staffName => text()();
  TextColumn get kind => text()();
  TextColumn get detailsJson => text()();

  @override
  Set<Column> get primaryKey => {orderId, seq};
}

/// Welche Stück einer Bestellung ein Bon bezahlt hat, mit Vorzeichen: der
/// Storno-Bon trägt Minus. Nur anfügen (Trigger).
class OrderPaymentRows extends Table {
  @override
  String get tableName => 'order_payments';

  TextColumn get receiptId => text()();
  TextColumn get orderLineId => text()();
  IntColumn get quantity => integer()();
  TextColumn get orderId => text()();

  @override
  Set<Column> get primaryKey => {receiptId, orderLineId};
}

/// Ein Zettel für die Küche: Runde, Storno, Tischwechsel oder Gang. Je Eintrag
/// im Protokoll und Station höchstens einer (eindeutiger Index).
@TableIndex(
  name: 'kitchen_slips_event_station',
  columns: {#orderId, #eventSeq, #station},
  unique: true,
)
class KitchenSlipRows extends Table {
  @override
  String get tableName => 'kitchen_slips';

  TextColumn get id => text()();
  TextColumn get orderId => text()();

  /// `round`, `cancel`, `move` oder `course`.
  TextColumn get kind => text()();
  IntColumn get eventSeq => integer()();

  /// `pending`, `printed`, `failed` oder `hidden`.
  TextColumn get state => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  /// Stufe 3a: die Station, für die der Zettel ist (`kitchen` oder ein
  /// Schlüssel aus `stationKeys`).
  TextColumn get station => text().withDefault(const Constant('kitchen'))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Ein Artikel, der heute ausverkauft ist (Stufe 3a), mit wem und seit wann.
/// Je Artikel höchstens eine Zeile.
class SoldOutItemRows extends Table {
  @override
  String get tableName => 'sold_out_items';

  TextColumn get itemId => text()();
  DateTimeColumn get since => dateTime()();
  TextColumn get staffId => text()();
  TextColumn get staffName => text()();

  @override
  Set<Column> get primaryKey => {itemId};
}

/// Ein Handgerät an dieser Kassa (Stufe 4b-1): wartend (noch nicht
/// gekoppelt, bis [expiresAt]) oder gekoppelt (seit [connectedSince]).
/// Der Schlüssel liegt nicht hier, sondern im geschützten Speicher.
class HandheldRows extends Table {
  @override
  String get tableName => 'handhelds';

  /// 32 Hex-Zeichen (klein).
  TextColumn get id => text()();

  /// Die Nummer des Handgeräts, ab 1; jede nur einmal.
  IntColumn get number => integer().unique()();

  /// Die Installation, an die die erste Begrüßung die Zeile bindet.
  TextColumn get installId => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get expiresAt => dateTime().nullable()();
  DateTimeColumn get connectedSince => dateTime().nullable()();
  DateTimeColumn get lastSeenAt => dateTime().nullable()();
  DateTimeColumn get removedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    "CHECK (length(id) = 32 AND id NOT GLOB '*[^0-9a-f]*')",
  ];
}

/// Ein ausgeführter Auftrag eines Handgeräts mit seiner Antwort (Stufe
/// 4b-1). Derselbe Auftrag bekommt dieselbe Antwort.
class HandheldCommandRows extends Table {
  @override
  String get tableName => 'handheld_commands';

  /// Die Nummer des Auftrags, die das Handgerät vergibt.
  TextColumn get id => text()();
  TextColumn get handheldId => text()();
  TextColumn get staffId => text()();
  TextColumn get kind => text()();
  DateTimeColumn get at => dateTime()();
  TextColumn get answerJson => text()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Am Handgerät (Stufe 4b-1): der Entwurf je Ort (`table:5`,
/// `order:<id>`, `counter:new`) und der gesendete Auftrag, solange seine
/// Antwort fehlt.
class HandheldDraftRows extends Table {
  @override
  String get tableName => 'handheld_drafts';

  TextColumn get place => text()();
  TextColumn get cartJson => text()();
  TextColumn get pendingCommandId => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {place};
}

/// Am Handgerät (Stufe 4b-2a): eine bar kassierte Zahlung, die das
/// Handgerät an die Kassa geschickt hat, bis der Kellner sie mit "Fertig"
/// bestätigt. Die Zeile steht, bevor der Auftrag hinausgeht, damit die
/// Frage nach der Antwort einen Neustart übersteht. Kein Betrag wird daraus
/// gebucht. An der Kassa bleibt die Tabelle leer.
class HandheldPaymentRows extends Table {
  @override
  String get tableName => 'handheld_payments';

  /// Die Kennung des Bons, die das Handgerät vergibt.
  TextColumn get receiptId => text()();

  /// Die Nummer des Auftrags.
  TextColumn get commandId => text()();
  TextColumn get orderId => text()();

  /// `table` oder `counter` (`OrderKind.wire`).
  TextColumn get orderKind => text()();
  IntColumn get orderNumber => integer()();

  /// Die bezahlten Stück: `[{"lineId": …, "quantity": …}]`.
  TextColumn get unitsJson => text()();
  IntColumn get dueCents => integer()();
  IntColumn get givenCents => integer()();
  TextColumn get staffId => text()();

  /// Wann "Bar abschließen" getippt wurde (Uhr des Handgeräts).
  DateTimeColumn get sentAt => dateTime()();

  /// `sent`, `paid`, `notPaid` oder `check`.
  TextColumn get state => text()();

  /// Die Angaben der Kassa bei `paid`, als JSON.
  TextColumn get answerJson => text().nullable()();

  @override
  Set<Column> get primaryKey => {receiptId};
}

/// Lager der Imbisskasse (1.23.0): eine Ware (Zutat oder Getränk). Der
/// Bestand ist die Summe ihrer [StockMoveRows]. Mengen in Tausendsteln der
/// Einheit (`piece`, `kg`, `liter`).
class StockItemRows extends Table {
  @override
  String get tableName => 'stock_items';

  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get unit => text()();
  IntColumn get minMilli => integer().nullable()();
  IntColumn get targetMilli => integer().nullable()();
  IntColumn get packMilli => integer().nullable()();
  IntColumn get position => integer()();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Eine Zutat eines Rezepts (1.23.0): Menge einer Ware je verkauftem Stück
/// eines Artikels (`item`) oder je gewählter Option (`option`). Ohne
/// Fremdschlüssel auf Artikel und Optionen: die Speisekarten-Datei darf sie
/// neu anlegen.
class StockRecipeRows extends Table {
  @override
  String get tableName => 'stock_recipes';

  TextColumn get ownerKind => text()();
  TextColumn get ownerId => text()();
  TextColumn get stockItemId => text().references(StockItemRows, #id)();
  IntColumn get amountMilli => integer()();

  @override
  Set<Column> get primaryKey => {ownerKind, ownerId, stockItemId};
}

/// Eine Bewegung im Lager (1.23.0): `sale` und `void` zu einem Bon,
/// `delivery`, `count` (die Differenz beim Zählen) und `waste`.
class StockMoveRows extends Table {
  @override
  String get tableName => 'stock_moves';

  IntColumn get id => integer().autoIncrement()();
  TextColumn get stockItemId => text().references(StockItemRows, #id)();
  IntColumn get deltaMilli => integer()();
  TextColumn get kind => text()();
  TextColumn get receiptId => text().nullable()();
  DateTimeColumn get at => dateTime()();
  TextColumn get staffId => text().nullable()();
  TextColumn get staffName => text().nullable()();
}

@DriftDatabase(
  tables: [
    BusinessRows,
    CategoryRows,
    ItemRows,
    ModifierTemplateRows,
    ModifierGroupRows,
    ModifierOptionRows,
    StaffRows,
    SettingsRows,
    TranslationRows,
    BusinessDayRows,
    CashMovementRows,
    ReceiptRows,
    ReceiptLineRows,
    ReceiptLineOptionRows,
    PaymentRows,
    PendingCardPaymentRows,
    SyncStateRows,
    RksvChainRows,
    RksvCertificateRows,
    RksvEntryRows,
    RksvStateRows,
    OutboxRows,
    ReportRows,
    VoucherRows,
    VoucherMovementRows,
    CustomerRows,
    ReceiptRecipientRows,
    ReceiptDeliveryRows,
    OrderRows,
    OrderLineRows,
    OrderEventRows,
    OrderPaymentRows,
    KitchenSlipRows,
    SoldOutItemRows,
    HandheldRows,
    HandheldCommandRows,
    HandheldDraftRows,
    HandheldPaymentRows,
    StockItemRows,
    StockRecipeRows,
    StockMoveRows,
  ],
)
class KassaDatabase extends _$KassaDatabase {
  KassaDatabase(super.e);

  @override
  int get schemaVersion => 18;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _createReceiptsVoidsIndex();
      // Höchstens ein offener Tag. NULL gilt in einem eindeutigen Index immer
      // als verschieden, darum der Ausdruck, der für offene Tage gleich ist.
      await customStatement(
        'CREATE UNIQUE INDEX business_days_one_open '
        'ON business_days ((closed_at IS NULL)) WHERE closed_at IS NULL',
      );
      for (final action in const ['UPDATE', 'DELETE']) {
        await customStatement(
          'CREATE TRIGGER cash_movements_no_${action.toLowerCase()} '
          'BEFORE $action ON cash_movements BEGIN '
          "SELECT RAISE(ABORT, 'Bargeld-Bewegungen sind unveränderlich'); END",
        );
      }
      await customStatement(
        'CREATE TRIGGER business_days_no_update_closed '
        'BEFORE UPDATE ON business_days WHEN OLD.closed_at IS NOT NULL BEGIN '
        "SELECT RAISE(ABORT, 'Abgeschlossene Tage sind unveränderlich'); END",
      );
      await customStatement(
        'CREATE TRIGGER business_days_no_delete '
        'BEFORE DELETE ON business_days BEGIN '
        "SELECT RAISE(ABORT, 'Tage können nicht gelöscht werden'); END",
      );
      for (final table in const [
        'receipts',
        'receipt_lines',
        'receipt_line_options',
        'payments',
      ]) {
        await _createReceiptGuards(table);
      }
      await _createRksvGuards();
      await _insertRksvState();
      await _createOutboxIndex();
      await _createOutboxTriggers();
      await _createStep9Guards();
      await _createStep10Guards();
      await _createStep11Guards();
      await _createStockIndex();
    },
    // Jeder Schritt prüft auch [to], damit die Tests der älteren Schritte
    // genau bis zu ihrer Version migrieren.
    onUpgrade: (m, from, to) async {
      if (from < 2 && to >= 2) {
        await m.addColumn(settingsRows, settingsRows.printerKind);
        await m.addColumn(settingsRows, settingsRows.printerAddress);
        await m.addColumn(settingsRows, settingsRows.printerName);
        await m.addColumn(settingsRows, settingsRows.printerColumns);
        await m.addColumn(businessRows, businessRows.addressLines);
        await m.addColumn(businessRows, businessRows.vatId);
        await m.addColumn(businessRows, businessRows.receiptFooter);
        await m.addColumn(paymentRows, paymentRows.provider);
        await m.addColumn(paymentRows, paymentRows.providerTxCode);
        await m.addColumn(paymentRows, paymentRows.cardScheme);
        await m.addColumn(paymentRows, paymentRows.cardLast4);
        // In der Form von Version 2: Schritt 8 fügt die Spalten dazu.
        await customStatement(_pendingCardPaymentsV2);
      }
      if (from < 3 && to >= 3) {
        // Mit dem Stand von Version 3 anlegen, nicht mit dem heutigen: die
        // Spalten von Version 6 kommen unten dazu.
        await customStatement(
          'CREATE TABLE IF NOT EXISTS "sync_state" ("id" INTEGER NOT NULL, '
          '"register_id" TEXT NULL, "register_name" TEXT NULL, '
          '"business_id" TEXT NULL, '
          '"pull_cursor" INTEGER NOT NULL DEFAULT 0, '
          '"initial_pull_done" INTEGER NOT NULL DEFAULT 0 '
          'CHECK ("initial_pull_done" IN (0, 1)), '
          '"last_pull_at" INTEGER NULL, "last_error" TEXT NULL, '
          '"blocked" INTEGER NOT NULL DEFAULT 0 '
          'CHECK ("blocked" IN (0, 1)), PRIMARY KEY ("id"))',
        );
      }
      if (from < 4 && to >= 4) {
        // Neu aufbauen, damit business_day_id leer sein darf. Ohne
        // Fremdschlüssel, sonst würde das Löschen der alten Tabelle an den
        // Verweisen von Zeilen und Zahlungen scheitern. Trigger und Index
        // entstehen danach wie in onCreate neu.
        await customStatement('PRAGMA foreign_keys = OFF');
        // Alte kaputte Verweise, die die Migration nicht verursacht hat,
        // dürfen sie nicht aufhalten; nur neue zählen (siehe unten).
        final brokenBefore = await _brokenReferences();
        await transaction(() async {
          for (final action in const ['update', 'delete']) {
            await customStatement('DROP TRIGGER IF EXISTS receipts_no_$action');
          }
          await customStatement(
            'DROP INDEX IF EXISTS receipts_voids_receipt_id',
          );
          // In der Form von Version 4: Schritt 8 fügt die Spalten dazu.
          await _rebuildReceiptsV4();
          await _createReceiptsVoidsIndex();
          await _createReceiptGuards('receipts');

          await m.addColumn(settingsRows, settingsRows.printerQrAsImage);
          // In der Form von Version 4: createTable legte die heutige Form an,
          // und Schritt 5 fände seine Spalte schon vor.
          await customStatement(_rksvChainsV4);
          await m.createTable(rksvCertificateRows);
          await m.createTable(rksvEntryRows);
          await m.createTable(rksvStateRows);
          await _createRksvGuards();
          await _insertRksvState();

          final brokenAfter = await _brokenReferences();
          final added = [
            for (final MapEntry(:key, :value) in brokenAfter.entries)
              if (value > (brokenBefore[key] ?? 0)) key,
          ];
          if (added.isNotEmpty) {
            throw StateError(
              'Verweise nach der Migration auf Version 4 kaputt: $added',
            );
          }
        });
        await customStatement('PRAGMA foreign_keys = ON');
      }
      if (from < 5 && to >= 5) {
        // Vorhandene Ketten signiert die Probe-Signatur. ADD COLUMN lässt die
        // Trigger der Tabelle stehen. Drift schreibt user_version erst danach
        // und ohne Transaktion darum: Wurde die App dazwischen beendet, ist
        // die Spalte schon da, und der Schritt fügt sie nicht noch einmal ein.
        final columns = await customSelect('PRAGMA table_info(rksv_chains)')
            .get();
        if (!columns.any((c) => c.read<String>('name') == 'unit')) {
          await m.addColumn(rksvChainRows, rksvChainRows.unit);
        }
      }
      if (from < 6 && to >= 6) {
        // Ganz oder gar nicht: drift setzt die Version erst nach allen
        // Schritten, ein halber Schritt würde beim nächsten Start an den
        // schon vorhandenen Spalten scheitern. Was hier angelegt wird, hat
        // die Form von Version 6. Drift schreibt user_version danach und ohne
        // Transaktion darum: Wurde die App dazwischen beendet, ist der Schritt
        // schon ganz da (die Liste gibt es nur dann), und er läuft nicht noch
        // einmal.
        final done = await customSelect(
          "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'outbox'",
        ).get();
        if (done.isEmpty) await _stepTo6(m);
      }
      if (from < 7 && to >= 7) {
        // Wie Schritt 6: ganz oder gar nicht, und wiederholbar, falls die App
        // vor dem Schreiben von user_version beendet wurde.
        final done = await customSelect(
          "SELECT 1 FROM sqlite_master WHERE type = 'table' "
          "AND name = 'translations'",
        ).get();
        if (done.isEmpty) await _stepTo7(m);
      }
      if (from < 8 && to >= 8) {
        // Wie Schritt 7: ganz oder gar nicht, und wiederholbar. Erledigt ist
        // er, wenn `payments` die Spalte `position` hat.
        final columns = await customSelect('PRAGMA table_info(payments)').get();
        if (!columns.any((c) => c.read<String>('name') == 'position')) {
          await _stepTo8(m);
        }
      }
      if (from < 9 && to >= 9) {
        // Wie Schritt 7: ganz oder gar nicht, und wiederholbar. Erledigt ist
        // er, wenn es die Tabelle `vouchers` gibt.
        final done = await customSelect(
          "SELECT 1 FROM sqlite_master WHERE type = 'table' "
          "AND name = 'vouchers'",
        ).get();
        if (done.isEmpty) await _stepTo9(m);
      }
      if (from < 10 && to >= 10) {
        // Wie Schritt 9: ganz oder gar nicht, und wiederholbar. Erledigt ist
        // er, wenn es die Tabelle `orders` gibt.
        final done = await customSelect(
          "SELECT 1 FROM sqlite_master WHERE type = 'table' "
          "AND name = 'orders'",
        ).get();
        if (done.isEmpty) await _stepTo10(m);
      }
      if (from < 11 && to >= 11) {
        // Wie Schritt 10: ganz oder gar nicht, und wiederholbar. Erledigt ist
        // er, wenn es die Tabelle `sold_out_items` gibt.
        final done = await customSelect(
          "SELECT 1 FROM sqlite_master WHERE type = 'table' "
          "AND name = 'sold_out_items'",
        ).get();
        if (done.isEmpty) await _stepTo11(m);
      }
      if (from < 12 && to >= 12) {
        // Wie Schritt 8: ganz oder gar nicht, und wiederholbar. Erledigt ist
        // er, wenn `settings` die Spalte `rooms` hat.
        final columns = await customSelect('PRAGMA table_info(settings)').get();
        if (!columns.any((c) => c.read<String>('name') == 'rooms')) {
          await _stepTo12(m);
        }
      }
      if (from < 13 && to >= 13) {
        // Ganz oder gar nicht, und wiederholbar: jede Spalte kommt nur dazu,
        // wenn sie fehlt, und nur leere zuständige Personen werden gefüllt.
        await _stepTo13(m);
      }
      if (from < 14 && to >= 14) {
        // Wie Schritt 13: ganz oder gar nicht, und wiederholbar. Jede Spalte
        // und jede Tabelle kommt nur dazu, wenn sie fehlt.
        await _stepTo14(m);
      }
      if (from < 15 && to >= 15) {
        // Wiederholbar: die Tabelle kommt nur dazu, wenn sie fehlt.
        await _stepTo15(m);
      }
      if (from < 16 && to >= 16) {
        // Wiederholbar: die Spalte kommt nur dazu, wenn sie fehlt.
        await _stepTo16(m);
      }
      if (from < 17 && to >= 17) {
        // Wiederholbar: jede Spalte kommt nur dazu, wenn sie fehlt.
        await _stepTo17(m);
      }
      if (from < 18 && to >= 18) {
        // Wiederholbar: jede Tabelle kommt nur dazu, wenn sie fehlt.
        await _stepTo18(m);
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  /// Schritt 6 in einer Transaktion.
  Future<void> _stepTo6(Migrator m) async {
    await transaction(() async {
      await m.addColumn(itemRows, itemRows.photoFileId);
      await m.addColumn(itemRows, itemRows.photoColor);
      await m.addColumn(businessRows, businessRows.logoFileId);
      await m.addColumn(businessRows, businessRows.logoPath);
      await m.addColumn(businessRows, businessRows.logoColor);
      await m.addColumn(syncStateRows, syncStateRows.deviceId);
      await m.addColumn(syncStateRows, syncStateRows.lastPushAt);
      await m.addColumn(syncStateRows, syncStateRows.photosAutoEnabled);
      await m.createTable(outboxRows);
      await m.createTable(reportRows);
      await _createOutboxIndex();
      await _createOutboxTriggers();
      await _fillOutboxWithExisting();
    });
  }

  /// Schritt 7 in einer Transaktion: Sprache und Küchenbon in den
  /// Einstellungen, die Tabelle der Übersetzungen, und der Abgleich holt
  /// einmal alles neu (die Übersetzungen kommen vom Server).
  Future<void> _stepTo7(Migrator m) async {
    await transaction(() async {
      await m.addColumn(settingsRows, settingsRows.language);
      await m.addColumn(settingsRows, settingsRows.kitchenMode);
      await m.addColumn(settingsRows, settingsRows.kitchenLanguage);
      await m.addColumn(settingsRows, settingsRows.kitchenPrinterKind);
      await m.addColumn(settingsRows, settingsRows.kitchenPrinterAddress);
      await m.addColumn(settingsRows, settingsRows.kitchenPrinterName);
      await m.addColumn(settingsRows, settingsRows.kitchenPrinterColumns);
      await m.addColumn(settingsRows, settingsRows.kitchenSkipCategories);
      await m.createTable(translationRows);
      await customStatement('UPDATE sync_state SET pull_cursor = 0');
    });
  }

  /// Schritt 8: gemischt zahlen, Trinkgeld, Rabatt und die vier Schalter.
  /// `payments` wird neu aufgebaut, weil der Schlüssel `{receiptId,
  /// position}` wird; vorhandene Zahlungen bekommen Stelle 0. Alles andere
  /// kommt als neue Spalte mit Vorgabe. Nichts geht in die Liste "noch zu
  /// senden", der Abgleich-Stand bleibt.
  Future<void> _stepTo8(Migrator m) async {
    // Wie Schritt 4: ohne Fremdschlüssel, und nur neue kaputte Verweise
    // zählen.
    await customStatement('PRAGMA foreign_keys = OFF');
    final brokenBefore = await _brokenReferences();
    await transaction(() async {
      for (final action in const ['update', 'delete']) {
        await customStatement('DROP TRIGGER IF EXISTS payments_no_$action');
      }
      // In der Form von Version 8: Schritt 9 fügt die Spalten dazu.
      await _rebuildPaymentsV8();
      await _createReceiptGuards('payments');

      await m.addColumn(receiptRows, receiptRows.tipCents);
      await m.addColumn(receiptRows, receiptRows.discountCents);
      await m.addColumn(receiptRows, receiptRows.discountPercent);
      await m.addColumn(receiptRows, receiptRows.discountAmountCents);
      await m.addColumn(receiptRows, receiptRows.discountReason);
      await m.addColumn(receiptLineRows, receiptLineRows.discountCents);
      await m.addColumn(receiptLineRows, receiptLineRows.ownDiscountPercent);
      await m.addColumn(receiptLineRows, receiptLineRows.ownDiscountCents);
      await m.addColumn(receiptLineRows, receiptLineRows.ownDiscountReason);
      await m.addColumn(
        pendingCardPaymentRows,
        pendingCardPaymentRows.cashPartCents,
      );
      await m.addColumn(
        pendingCardPaymentRows,
        pendingCardPaymentRows.tipCents,
      );
      await m.addColumn(settingsRows, settingsRows.splitPayment);
      await m.addColumn(settingsRows, settingsRows.cardTip);
      await m.addColumn(settingsRows, settingsRows.discountAccess);
      await m.addColumn(settingsRows, settingsRows.openAmountAccess);

      final brokenAfter = await _brokenReferences();
      final added = [
        for (final MapEntry(:key, :value) in brokenAfter.entries)
          if (value > (brokenBefore[key] ?? 0)) key,
      ];
      if (added.isNotEmpty) {
        throw StateError(
          'Verweise nach der Migration auf Version 8 kaputt: $added',
        );
      }
    });
    await customStatement('PRAGMA foreign_keys = ON');
  }

  /// Schritt 9 in einer Transaktion: Pfand zurück, Gutschein, Rechnung an
  /// Firma und der digitale Beleg. Neue Spalten mit Vorgabe (kein Bon
  /// bekommt einen Schlüssel der Seite), fünf neue Tabellen mit ihren
  /// Schutz-Triggern (keine für die Liste "noch zu senden": die Einträge
  /// schreibt der Code selbst). Hat die Kassa ihr erstes Laden schon hinter
  /// sich, merkt sie sich, dass sie Firmenkunden und Gutscheine nachholen
  /// muss (1.11.0 hat sie überlesen); der Stand des Abholens bleibt.
  Future<void> _stepTo9(Migrator m) async {
    await transaction(() async {
      await m.addColumn(settingsRows, settingsRows.depositReturnAccess);
      await m.addColumn(settingsRows, settingsRows.voucher);
      await m.addColumn(settingsRows, settingsRows.invoice);
      await m.addColumn(settingsRows, settingsRows.receiptMode);
      await m.addColumn(receiptRows, receiptRows.publicToken);
      await m.addColumn(paymentRows, paymentRows.voucherId);
      await m.addColumn(paymentRows, paymentRows.voucherCode);
      await m.addColumn(paymentRows, paymentRows.voucherBalanceAfterCents);
      await m.createTable(voucherRows);
      await m.createIndex(vouchersCode);
      await m.createTable(voucherMovementRows);
      await m.createTable(customerRows);
      await m.createTable(receiptRecipientRows);
      await m.createTable(receiptDeliveryRows);
      await _createStep9Guards();
      await m.addColumn(syncStateRows, syncStateRows.catchUpPending);
      await customStatement(
        'UPDATE sync_state SET catch_up_pending = 1 WHERE initial_pull_done = 1',
      );
    });
  }

  /// Schritt 10 in einer Transaktion: offene Bestellungen. Neue Spalten mit
  /// Vorgabe (kein Bon bekommt eine Bestellung, der Entwurf, die offenen
  /// Kartenzahlungen, die Kopplung und der Stand des Abgleichs bleiben), fünf
  /// neue Tabellen mit ihren Schutz-Triggern (keine für die Liste "noch zu
  /// senden": die Einträge schreibt der Code selbst).
  Future<void> _stepTo10(Migrator m) async {
    await transaction(() async {
      await m.addColumn(settingsRows, settingsRows.registerKind);
      await m.addColumn(settingsRows, settingsRows.tableCount);
      await m.addColumn(settingsRows, settingsRows.orderCancelChefOnly);
      await m.addColumn(receiptRows, receiptRows.orderId);
      await m.addColumn(receiptRows, receiptRows.orderName);
      await m.addColumn(businessDayRows, businessDayRows.openOrderCount);
      await m.addColumn(businessDayRows, businessDayRows.openOrderCents);
      await m.addColumn(pendingCardPaymentRows, pendingCardPaymentRows.orderId);
      // In der Form von Version 10: Schritt 11 fügt die Spalten dazu.
      await customStatement(_ordersV10);
      await customStatement(_orderLinesV10);
      await m.createIndex(orderLinesOrderId);
      await m.createTable(orderEventRows);
      await m.createIndex(orderEventsBusinessDayId);
      await m.createTable(orderPaymentRows);
      await customStatement(_kitchenSlipsV10);
      await _createStep10Guards();
    });
  }

  /// Schritt 11 in einer Transaktion: Stationen, Gänge, ausverkauft. Neue
  /// Spalten mit Vorgabe, dann die Zeilen aus 1.13.0 füllen (Station `kitchen`,
  /// wo die Zeile für die Küche war, sonst leer; Gang 1; alle Zettel für die
  /// Küche), erst danach der Schutz-Trigger und der eindeutige Index. Der
  /// Code von 1.13.0 legt je Eintrag im Protokoll höchstens einen Zettel an;
  /// hätte eine Datenbank doch zwei, bleibt der älteste, damit der Index
  /// entstehen kann. Keine Trigger für die Liste "noch zu senden".
  Future<void> _stepTo11(Migrator m) async {
    await transaction(() async {
      await m.addColumn(settingsRows, settingsRows.stations);
      await m.addColumn(settingsRows, settingsRows.categoryStations);
      await m.addColumn(settingsRows, settingsRows.courses);
      await m.addColumn(orderRows, orderRows.courseCalled);
      await m.addColumn(orderLineRows, orderLineRows.station);
      await m.addColumn(orderLineRows, orderLineRows.course);
      await m.addColumn(kitchenSlipRows, kitchenSlipRows.station);
      await m.createTable(soldOutItemRows);
      // Der Trigger order_lines_no_update_route gibt es noch nicht: die
      // Vorgabe darf noch geschrieben werden.
      await customStatement(
        "UPDATE order_lines SET station = 'kitchen' WHERE for_kitchen = 1",
      );
      // Zettel zum selben Eintrag und derselben Station: der älteste bleibt
      // (bei gleicher Zeit der mit der kleinsten Kennung).
      await customStatement(
        'DELETE FROM kitchen_slips WHERE EXISTS (SELECT 1 FROM kitchen_slips '
        'o WHERE o.order_id = kitchen_slips.order_id AND o.event_seq = '
        'kitchen_slips.event_seq AND o.station = kitchen_slips.station AND '
        '(o.created_at < kitchen_slips.created_at OR (o.created_at = '
        'kitchen_slips.created_at AND o.id < kitchen_slips.id)))',
      );
      await m.createIndex(kitchenSlipsEventStation);
      await _createStep11Guards();
    });
  }

  /// Schritt 12 in einer Transaktion: Räume in den Einstellungen (Vorgabe
  /// `[]`) und Allergene am Artikel (kein Wert: nicht erfasst). Nur die zwei
  /// Spalten; keine Zeile sonst ändert sich, kein Trigger und kein Index
  /// kommt dazu oder fällt weg.
  Future<void> _stepTo12(Migrator m) async {
    await transaction(() async {
      await m.addColumn(settingsRows, settingsRows.rooms);
      await m.addColumn(itemRows, itemRows.allergens);
    });
  }

  /// Schritt 13 in einer Transaktion: die zuständige Person an der
  /// Bestellung (gefüllt aus der Person, die geöffnet hat, für offene und
  /// geschlossene) und die drei Einstellungen von Stufe 4a (Vorgaben `all`,
  /// aus, aus). Wie Schritt 12 prüft er jede Spalte, bevor er sie anlegt;
  /// ein zweites Mal ändert er nichts. Kein Trigger und kein Index kommt
  /// dazu oder fällt weg.
  Future<void> _stepTo13(Migrator m) async {
    await transaction(() async {
      Future<Set<String>> columnsOf(String table) async => {
        for (final c in await customSelect('PRAGMA table_info($table)').get())
          c.read<String>('name'),
      };
      final orders = await columnsOf('orders');
      if (!orders.contains('owner_id')) {
        await m.addColumn(orderRows, orderRows.ownerId);
      }
      if (!orders.contains('owner_name')) {
        await m.addColumn(orderRows, orderRows.ownerName);
      }
      await customStatement(
        'UPDATE orders SET owner_id = opened_by_id, '
        'owner_name = opened_by_name WHERE owner_id IS NULL',
      );
      final settings = await columnsOf('settings');
      if (!settings.contains('table_access')) {
        await m.addColumn(settingsRows, settingsRows.tableAccess);
      }
      if (!settings.contains('logout_after_order')) {
        await m.addColumn(settingsRows, settingsRows.logoutAfterOrder);
      }
      if (!settings.contains('tip_payout_cash')) {
        await m.addColumn(settingsRows, settingsRows.tipPayoutCash);
      }
    });
  }

  /// Schritt 14 in einer Transaktion (Stufe 4b-1): die Rolle des Geräts und
  /// die Verbindung zur Kassa in den Einstellungen (Vorgabe: Kassa), die
  /// Tabellen der Handgeräte, ihrer Aufträge und der Entwürfe am Handgerät,
  /// alle leer. Sonst ändert sich nichts.
  Future<void> _stepTo14(Migrator m) async {
    await transaction(() async {
      final settings = {
        for (final c in await customSelect('PRAGMA table_info(settings)').get())
          c.read<String>('name'),
      };
      if (!settings.contains('device_role')) {
        await m.addColumn(settingsRows, settingsRows.deviceRole);
      }
      if (!settings.contains('register_name')) {
        await m.addColumn(settingsRows, settingsRows.registerName);
      }
      if (!settings.contains('register_address')) {
        await m.addColumn(settingsRows, settingsRows.registerAddress);
      }
      if (!settings.contains('handheld_number')) {
        await m.addColumn(settingsRows, settingsRows.handheldNumber);
      }
      final tables = {
        for (final t in await customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table'",
        ).get())
          t.read<String>('name'),
      };
      if (!tables.contains('handhelds')) await m.createTable(handheldRows);
      if (!tables.contains('handheld_commands')) {
        await m.createTable(handheldCommandRows);
      }
      if (!tables.contains('handheld_drafts')) {
        await m.createTable(handheldDraftRows);
      }
    });
  }

  /// Schritt 17 (1.22.0): `origin` an Kategorien und Artikeln, alle
  /// vorhandenen Zeilen `menu`. Keine Zeile ändert sonst etwas.
  Future<void> _stepTo17(Migrator m) async {
    await transaction(() async {
      Future<Set<String>> columns(String table) async => {
        for (final c in await customSelect('PRAGMA table_info($table)').get())
          c.read<String>('name'),
      };
      if (!(await columns('categories')).contains('origin')) {
        await m.addColumn(categoryRows, categoryRows.origin);
      }
      if (!(await columns('items')).contains('origin')) {
        await m.addColumn(itemRows, itemRows.origin);
      }
    });
  }

  /// Schritt 18 in einer Transaktion (1.23.0): die drei Tabellen des Lagers,
  /// leer, mit dem Index der Bewegungen je Bon. Sonst ändert sich nichts.
  Future<void> _stepTo18(Migrator m) async {
    await transaction(() async {
      final tables = {
        for (final r in await customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table'",
        ).get())
          r.read<String>('name'),
      };
      if (!tables.contains('stock_items')) await m.createTable(stockItemRows);
      if (!tables.contains('stock_recipes')) {
        await m.createTable(stockRecipeRows);
      }
      if (!tables.contains('stock_moves')) await m.createTable(stockMoveRows);
      await _createStockIndex();
    });
  }

  /// Bewegungen je Bon (für den Storno) und je Ware (für den Bestand).
  Future<void> _createStockIndex() async {
    await customStatement(
      'CREATE INDEX IF NOT EXISTS stock_moves_receipt '
      'ON stock_moves (receipt_id) WHERE receipt_id IS NOT NULL',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS stock_moves_item '
      'ON stock_moves (stock_item_id)',
    );
  }

  /// Schritt 15 in einer Transaktion (Stufe 4b-2a): die Tabelle der
  /// Zahlungen am Handgerät, leer. Sonst ändert sich nichts.
  /// Schritt 16 (Angebote): die Spalte `business.plan`. Eine gekoppelte
  /// Kassa holt danach einmal alles ab 0 nach (wie nach Schritt 9), damit sie
  /// ein Angebot kennt, das der Anbieter schon vor dem Update festgelegt hat:
  /// 1.18.0 hat den Schlüssel `plan` überlesen und den Cursor weiter gerückt.
  Future<void> _stepTo16(Migrator m) async {
    await transaction(() async {
      final business = {
        for (final c in await customSelect('PRAGMA table_info(business)').get())
          c.read<String>('name'),
      };
      if (!business.contains('plan')) {
        await m.addColumn(businessRows, businessRows.plan);
      }
      await customStatement(
        'UPDATE sync_state SET catch_up_pending = 1 WHERE initial_pull_done = 1',
      );
    });
  }

  Future<void> _stepTo15(Migrator m) async {
    await transaction(() async {
      final tables = {
        for (final t in await customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table'",
        ).get())
          t.read<String>('name'),
      };
      if (!tables.contains('handheld_payments')) {
        await m.createTable(handheldPaymentRows);
      }
    });
  }

  /// Station und Gang einer bestellten Zeile ändern sich nie. Der Trigger
  /// `order_lines_no_update_fixed` von Version 10 bleibt, wie er ist.
  Future<void> _createStep11Guards() async {
    await customStatement(
      'CREATE TRIGGER order_lines_no_update_route BEFORE UPDATE OF station, '
      'course ON order_lines BEGIN '
      "SELECT RAISE(ABORT, 'Station und Gang einer bestellten Zeile sind "
      "unveränderlich'); END",
    );
  }

  /// `orders`, `order_lines` und `kitchen_slips`, wie Version 10 sie angelegt
  /// hat (ohne die Spalten von Version 11).
  static const _ordersV10 =
      'CREATE TABLE "orders" ("id" TEXT NOT NULL, "kind" TEXT NOT NULL, '
      '"number" INTEGER NOT NULL, "state" TEXT NOT NULL, '
      '"opened_at" INTEGER NOT NULL, "opened_by_id" TEXT NOT NULL, '
      '"opened_by_name" TEXT NOT NULL, "closed_at" INTEGER NULL, '
      '"draft_json" TEXT NULL, "locked_by_payment_id" TEXT NULL, '
      '"interim_current" INTEGER NOT NULL DEFAULT 0 '
      'CHECK ("interim_current" IN (0, 1)), '
      '"next_seq" INTEGER NOT NULL DEFAULT 1, PRIMARY KEY ("id"))';

  static const _orderLinesV10 =
      'CREATE TABLE "order_lines" ("id" TEXT NOT NULL, '
      '"order_id" TEXT NOT NULL, "round_id" TEXT NOT NULL, '
      '"round" INTEGER NOT NULL, "position" INTEGER NOT NULL, '
      '"item_id" TEXT NOT NULL, "snapshot_json" TEXT NOT NULL, '
      '"unit_price_cents" INTEGER NOT NULL, '
      '"unit_deposit_cents" INTEGER NOT NULL, '
      '"for_kitchen" INTEGER NOT NULL CHECK ("for_kitchen" IN (0, 1)), '
      '"ordered_quantity" INTEGER NOT NULL, '
      '"cancelled_quantity" INTEGER NOT NULL DEFAULT 0, '
      '"paid_quantity" INTEGER NOT NULL DEFAULT 0, '
      '"created_at" INTEGER NOT NULL, "staff_id" TEXT NOT NULL, '
      '"staff_name" TEXT NOT NULL, PRIMARY KEY ("id"), '
      'CHECK (cancelled_quantity >= 0 AND paid_quantity >= 0 AND '
      'cancelled_quantity + paid_quantity <= ordered_quantity))';

  static const _kitchenSlipsV10 =
      'CREATE TABLE "kitchen_slips" ("id" TEXT NOT NULL, '
      '"order_id" TEXT NOT NULL, "kind" TEXT NOT NULL, '
      '"event_seq" INTEGER NOT NULL, "state" TEXT NOT NULL, '
      '"created_at" INTEGER NOT NULL, "updated_at" INTEGER NOT NULL, '
      'PRIMARY KEY ("id"))';

  /// Höchstens eine offene Bestellung je Tisch (an der Theke darf eine Nummer
  /// doppelt vorkommen), Protokoll und Zahlungen der Bestellungen sind
  /// unveränderlich, eine bestellte Zeile behält Schnappschuss, Preise und
  /// bestellte Menge und wird nie gelöscht.
  Future<void> _createStep10Guards() async {
    await customStatement(
      'CREATE UNIQUE INDEX orders_open_table ON orders (number) '
      "WHERE kind = 'table' AND state = 'open'",
    );
    for (final table in const ['order_events', 'order_payments']) {
      for (final action in const ['UPDATE', 'DELETE']) {
        await customStatement(
          'CREATE TRIGGER ${table}_no_${action.toLowerCase()} '
          'BEFORE $action ON $table BEGIN '
          "SELECT RAISE(ABORT, 'Das Protokoll der Bestellungen ist "
          "unveränderlich'); END",
        );
      }
    }
    await customStatement(
      'CREATE TRIGGER order_lines_no_delete BEFORE DELETE ON order_lines BEGIN '
      "SELECT RAISE(ABORT, 'Bestellte Zeilen können nicht gelöscht werden'); "
      'END',
    );
    await customStatement(
      'CREATE TRIGGER order_lines_no_update_fixed BEFORE UPDATE OF '
      'snapshot_json, unit_price_cents, unit_deposit_cents, ordered_quantity '
      'ON order_lines BEGIN '
      "SELECT RAISE(ABORT, 'Eine bestellte Zeile behält Schnappschuss, Preis "
      "und bestellte Menge'); END",
    );
  }

  /// Bewegungen, Empfänger und Belegerteilung sind unveränderlich. Ein
  /// Gutschein behält Code und Wert und wird nie gelöscht; dieselben Werte
  /// noch einmal zu schreiben (wie beim Abgleich) geht.
  Future<void> _createStep9Guards() async {
    for (final (table, message) in const [
      ('voucher_movements', 'Gutschein-Bewegungen sind unveränderlich'),
      ('receipt_recipients', 'Rechnungsempfänger sind unveränderlich'),
      ('receipt_deliveries', 'Belegerteilungen sind unveränderlich'),
    ]) {
      for (final action in const ['UPDATE', 'DELETE']) {
        await customStatement(
          'CREATE TRIGGER ${table}_no_${action.toLowerCase()} '
          'BEFORE $action ON $table BEGIN '
          "SELECT RAISE(ABORT, '$message'); END",
        );
      }
    }
    await customStatement(
      'CREATE TRIGGER vouchers_no_update_code_value '
      'BEFORE UPDATE ON vouchers WHEN NEW.code IS NOT OLD.code '
      'OR NEW.value_cents IS NOT OLD.value_cents BEGIN '
      "SELECT RAISE(ABORT, 'Code und Wert eines Gutscheins bleiben'); END",
    );
    await customStatement(
      'CREATE TRIGGER vouchers_no_delete '
      'BEFORE DELETE ON vouchers BEGIN '
      "SELECT RAISE(ABORT, 'Gutscheine können nicht gelöscht werden'); END",
    );
  }

  /// `pending_card_payments`, wie Version 2 sie angelegt hat.
  static const _pendingCardPaymentsV2 =
      'CREATE TABLE "pending_card_payments" ("id" TEXT NOT NULL, '
      '"cart_json" TEXT NOT NULL, "amount_cents" INTEGER NOT NULL, '
      '"staff_id" TEXT NOT NULL, "staff_name" TEXT NOT NULL, '
      '"started_at" INTEGER NOT NULL, "state" TEXT NOT NULL, '
      'PRIMARY KEY(id))';

  /// Die Spalten von `receipts` in Version 4.
  static const _receiptsV4Columns =
      '"id", "number", "created_at", "staff_id", "staff_name", '
      '"business_day_id", "kind", "voids_receipt_id", "goods_cents", '
      '"deposit_cents", "total_cents"';

  /// `receipts` in der Form von Version 4 neu aufbauen (`business_day_id`
  /// darf leer sein), wie `alterTable` es täte: neue Tabelle, Zeilen kopieren,
  /// alte weg, umbenennen. Trigger und Index entfernt und legt der Aufrufer an,
  /// andere gibt es in Version 3 an `receipts` nicht.
  Future<void> _rebuildReceiptsV4() async {
    await customStatement(
      'CREATE TABLE "tmp_for_copy_receipts" ("id" TEXT NOT NULL, '
      '"number" INTEGER NOT NULL UNIQUE, "created_at" INTEGER NOT NULL, '
      '"staff_id" TEXT NOT NULL, "staff_name" TEXT NOT NULL, '
      '"business_day_id" TEXT NULL REFERENCES business_days(id), '
      '"kind" TEXT NOT NULL, '
      '"voids_receipt_id" TEXT NULL REFERENCES receipts(id), '
      '"goods_cents" INTEGER NOT NULL, "deposit_cents" INTEGER NOT NULL, '
      '"total_cents" INTEGER NOT NULL, PRIMARY KEY(id))',
    );
    await customStatement(
      'INSERT INTO "tmp_for_copy_receipts" ($_receiptsV4Columns) '
      'SELECT $_receiptsV4Columns FROM "receipts"',
    );
    await customStatement('DROP TABLE "receipts"');
    // Wie alterTable: ohne die Prüfung des ganzen Schemas umbenennen, die an
    // Verweisen auf die eben gelöschte Tabelle scheitern kann.
    await customStatement('PRAGMA legacy_alter_table = 1');
    await customStatement(
      'ALTER TABLE "tmp_for_copy_receipts" RENAME TO "receipts"',
    );
    await customStatement('PRAGMA legacy_alter_table = 0');
  }

  /// Die Spalten von `payments` in Version 7.
  static const _paymentsV7Columns =
      '"receipt_id", "kind", "amount_cents", "given_cents", "change_cents", '
      '"provider", "provider_tx_code", "card_scheme", "card_last4"';

  /// `payments` in der Form von Version 8 neu aufbauen (Schlüssel
  /// `{receiptId, position}`, Trinkgeld), wie `alterTable` es täte; die
  /// vorhandenen Zahlungen bekommen Stelle 0 und kein Trinkgeld. Die Trigger
  /// entfernt und legt der Aufrufer an.
  Future<void> _rebuildPaymentsV8() async {
    await customStatement(
      'CREATE TABLE "tmp_for_copy_payments" ("receipt_id" TEXT NOT NULL '
      'REFERENCES receipts (id), "position" INTEGER NOT NULL DEFAULT 0, '
      '"kind" TEXT NOT NULL, "amount_cents" INTEGER NOT NULL, '
      '"given_cents" INTEGER NOT NULL, "change_cents" INTEGER NOT NULL, '
      '"provider" TEXT NULL, "provider_tx_code" TEXT NULL, '
      '"card_scheme" TEXT NULL, "card_last4" TEXT NULL, '
      '"tip_cents" INTEGER NOT NULL DEFAULT 0, "tip_staff_id" TEXT NULL, '
      '"tip_staff_name" TEXT NULL, PRIMARY KEY ("receipt_id", "position"))',
    );
    await customStatement(
      'INSERT INTO "tmp_for_copy_payments" ($_paymentsV7Columns) '
      'SELECT $_paymentsV7Columns FROM "payments"',
    );
    await customStatement('DROP TABLE "payments"');
    await customStatement('PRAGMA legacy_alter_table = 1');
    await customStatement(
      'ALTER TABLE "tmp_for_copy_payments" RENAME TO "payments"',
    );
    await customStatement('PRAGMA legacy_alter_table = 0');
  }

  /// `rksv_chains`, wie Version 4 sie angelegt hat (ohne `unit`).
  static const _rksvChainsV4 =
      'CREATE TABLE "rksv_chains" ("chain" INTEGER NOT NULL, '
      '"mode" TEXT NOT NULL, "cash_box_id" TEXT NOT NULL, '
      '"zda_id" TEXT NOT NULL, "cert_serial" TEXT NOT NULL '
      'REFERENCES rksv_certificates(serial_hex), '
      '"started_at" INTEGER NOT NULL, "ended_at" INTEGER NULL, '
      'PRIMARY KEY(chain))';

  /// Zahl der kaputten Verweise je Tabelle, Zieltabelle und Fremdschlüssel.
  /// Gezählt statt nach rowid verglichen, weil der Neuaufbau einer Tabelle
  /// die rowids neu vergeben darf.
  Future<Map<String, int>> _brokenReferences() async {
    final rows = await customSelect('PRAGMA foreign_key_check').get();
    final counts = <String, int>{};
    for (final row in rows) {
      final key =
          '${row.data['table']} -> ${row.data['parent']} '
          '(${row.data['fkid']})';
      counts[key] = (counts[key] ?? 0) + 1;
    }
    return counts;
  }

  /// Höchstens ein Storno je Bon.
  Future<void> _createReceiptsVoidsIndex() => customStatement(
    'CREATE UNIQUE INDEX receipts_voids_receipt_id '
    'ON receipts (voids_receipt_id)',
  );

  Future<void> _createReceiptGuards(String table) async {
    for (final action in const ['UPDATE', 'DELETE']) {
      await customStatement(
        'CREATE TRIGGER ${table}_no_${action.toLowerCase()} '
        'BEFORE $action ON $table BEGIN '
        "SELECT RAISE(ABORT, 'Bons sind unveränderlich'); END",
      );
    }
  }

  /// Protokoll und Zertifikate sind unveränderlich, Ketten nur, solange sie
  /// laufen, und gelöscht wird keine.
  Future<void> _createRksvGuards() async {
    for (final action in const ['UPDATE', 'DELETE']) {
      await customStatement(
        'CREATE TRIGGER rksv_entries_no_${action.toLowerCase()} '
        'BEFORE $action ON rksv_entries BEGIN '
        "SELECT RAISE(ABORT, 'Das Protokoll ist unveränderlich'); END",
      );
      await customStatement(
        'CREATE TRIGGER rksv_certificates_no_${action.toLowerCase()} '
        'BEFORE $action ON rksv_certificates BEGIN '
        "SELECT RAISE(ABORT, 'Zertifikate sind unveränderlich'); END",
      );
    }
    await customStatement(
      'CREATE TRIGGER rksv_chains_no_update_ended '
      'BEFORE UPDATE ON rksv_chains WHEN OLD.ended_at IS NOT NULL BEGIN '
      "SELECT RAISE(ABORT, 'Beendete Ketten sind unveränderlich'); END",
    );
    await customStatement(
      'CREATE TRIGGER rksv_chains_no_delete '
      'BEFORE DELETE ON rksv_chains BEGIN '
      "SELECT RAISE(ABORT, 'Ketten können nicht gelöscht werden'); END",
    );
  }

  /// Eine Zeile je Sache; nur Artikel-Änderungen dürfen mehrfach vorkommen.
  Future<void> _createOutboxIndex() => customStatement(
    'CREATE UNIQUE INDEX outbox_entity ON outbox (kind, ref) '
    "WHERE kind <> 'item_change'",
  );

  /// Jede Zeile, die gesendet werden muss, stellt sich selbst in die Liste,
  /// in derselben Transaktion: zuerst `rev` einer wartenden (oder abgelehnten)
  /// Zeile anheben, sonst eine neue anlegen. So geht eine Änderung nicht
  /// verloren, die während des Sendens geschieht, und kein Schreiber im Code
  /// kann es vergessen. Ein Bon nimmt seinen Eintrag im Protokoll mit.
  Future<void> _createOutboxTriggers() async {
    Future<void> trigger(
      String table,
      String event,
      String kind,
      String ref,
    ) => customStatement(
      'CREATE TRIGGER outbox_${table}_${event.toLowerCase()} '
      'AFTER $event ON $table BEGIN '
      // `kind <> 'item_change'` lässt das UPDATE den Teilindex outbox_entity
      // nehmen, sonst liest es die ganze Liste.
      'UPDATE outbox SET rev = rev + 1 '
      "WHERE kind = '$kind' AND kind <> 'item_change' AND ref = $ref; "
      "INSERT OR IGNORE INTO outbox (kind, ref) VALUES ('$kind', $ref); END",
    );
    await trigger('receipts', 'INSERT', 'receipt', 'NEW.id');
    await trigger('rksv_entries', 'INSERT', 'receipt', 'NEW.receipt_id');
    await trigger('business_days', 'INSERT', 'day', 'NEW.id');
    await trigger('business_days', 'UPDATE', 'day', 'NEW.id');
    await trigger('cash_movements', 'INSERT', 'cash_movement', 'NEW.id');
    await trigger(
      'rksv_certificates',
      'INSERT',
      'rksv_certificate',
      'NEW.serial_hex',
    );
    await trigger('rksv_chains', 'INSERT', 'rksv_chain', 'NEW.chain');
    await trigger('rksv_chains', 'UPDATE', 'rksv_chain', 'NEW.chain');
    await trigger('reports', 'INSERT', 'report', 'NEW.id');
    await trigger('reports', 'UPDATE', 'report', 'NEW.id');
  }

  /// Migration auf Version 6: alles Vorhandene einmal in die Liste, in der
  /// Reihenfolge, in der der Server es braucht (Zertifikat und Kette vor den
  /// Bons, der Tag vor seinen Bons). Ist die Kassa schon gekoppelt, kommen die
  /// fünf Felder jedes Artikels als Änderung dazu: seit Stufe 1 lassen sie sich
  /// am Tablet ändern, ohne dass der Server davon erfuhr, und der Stand der
  /// Theke soll gewinnen.
  Future<void> _fillOutboxWithExisting() async {
    for (final sql in const [
      "SELECT 'rksv_certificate', serial_hex FROM rksv_certificates "
          'ORDER BY rowid',
      "SELECT 'rksv_chain', CAST(chain AS TEXT) FROM rksv_chains "
          'ORDER BY chain',
      "SELECT 'day', id FROM business_days ORDER BY opened_at, rowid",
      "SELECT 'cash_movement', id FROM cash_movements "
          'ORDER BY created_at, rowid',
      "SELECT 'receipt', id FROM receipts ORDER BY number",
    ]) {
      await customStatement('INSERT OR IGNORE INTO outbox (kind, ref) $sql');
    }
    final paired = await customSelect(
      'SELECT 1 FROM sync_state WHERE id = 1 AND register_id IS NOT NULL',
    ).get();
    if (paired.isEmpty) return;
    final now = DateTime.now();
    // Liest die Artikel mit rohem SQL: die Tabellenklasse itemRows hat
    // Spalten späterer Versionen (z. B. origin seit 17), die eine Datei von
    // Version 5 noch nicht hat. outboxRows schreibt nur Spalten, die es seit
    // Version 6 gibt.
    // Stillgelegte Artikel nicht: die kennt der Server oft nicht, sie kämen
    // als unknown_item zurück.
    final items = await customSelect(
      'SELECT id, price_cents, in_sale, favorite, deposit_cents, tags '
      'FROM items WHERE archived = 0',
    ).get();
    for (final item in items) {
      final values = <String, Object>{
        'priceCents': item.read<int>('price_cents'),
        'inSale': item.read<bool>('in_sale'),
        'favorite': item.read<bool>('favorite'),
        'depositCents': item.read<int>('deposit_cents'),
        'tags': [
          for (final tag in item.read<String>('tags').split(','))
            if (tag.isNotEmpty) tag,
        ],
      };
      for (final MapEntry(:key, :value) in values.entries) {
        await into(outboxRows).insert(
          OutboxRowsCompanion.insert(
            kind: 'item_change',
            ref: item.read<String>('id'),
            field: Value(key),
            value: Value(jsonEncode(value)),
            changedAt: Value(now),
          ),
        );
      }
    }
  }

  Future<void> _insertRksvState() =>
      into(rksvStateRows).insert(const RksvStateRowsCompanion(id: Value(1)));
}
