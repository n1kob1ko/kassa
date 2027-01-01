// Einstellungen der Kassa und der Entwurf des offenen Bons.

import 'dart:convert';

import 'package:drift/drift.dart';

import '../core/app_language.dart';
import '../core/enums.dart';
import '../domain/device_role.dart';
import '../domain/feature_access.dart';
import '../domain/room.dart';
import '../domain/table_access.dart';
import 'database.dart';
import 'kitchen_slip_repository.dart';
import 'room_settings.dart';
import 'station_settings.dart';

enum AppThemeMode { system, light, dark }

enum PrinterKind { none, network, usb, bluetooth }

/// Die Zahl der Tische liegt zwischen diesen Grenzen.
const minTableCount = 1;
const maxTableCount = 99;

class RegisterSettings {
  const RegisterSettings({
    this.cashDrawerEnabled = true,
    this.showImages = false,
    this.themeMode = AppThemeMode.system,
    this.voidRequiresChef = false,
    this.printerKind = PrinterKind.none,
    this.printerAddress,
    this.printerName,
    this.printerColumns = 48,
    this.printerQrAsImage = false,
    this.language = AppLanguage.de,
    this.kitchenMode = KitchenMode.off,
    this.kitchenLanguage = AppLanguage.de,
    this.kitchenPrinterKind = PrinterKind.none,
    this.kitchenPrinterAddress,
    this.kitchenPrinterName,
    this.kitchenPrinterColumns = 48,
    this.kitchenSkipCategories = const {},
    this.splitPaymentEnabled = false,
    this.cardTipEnabled = false,
    this.discountAccess = FeatureAccess.off,
    this.openAmountAccess = FeatureAccess.off,
    this.depositReturnAccess = FeatureAccess.off,
    this.voucherEnabled = false,
    this.invoiceEnabled = false,
    this.receiptMode = ReceiptMode.alwaysPrint,
    this.registerKind = RegisterKind.imbiss,
    this.tableCount = 12,
    this.orderCancelChefOnly = false,
    this.stations = const [],
    this.categoryStations = const {},
    this.coursesEnabled = false,
    this.rooms = const [],
    this.tableAccess = TableAccess.all,
    this.logoutAfterOrder = false,
    this.tipPayoutCash = false,
  });

  final bool cashDrawerEnabled;
  final bool showImages;
  final AppThemeMode themeMode;
  final bool voidRequiresChef;
  final PrinterKind printerKind;
  final String? printerAddress;
  final String? printerName;
  final int printerColumns;

  /// Den QR-Code als Bild drucken statt mit dem QR-Befehl des Druckers.
  final bool printerQrAsImage;

  /// Sprache der Oberfläche.
  final AppLanguage language;

  /// Wohin der Küchenbon geht und in welcher Sprache er gedruckt wird.
  final KitchenMode kitchenMode;
  final AppLanguage kitchenLanguage;
  final PrinterKind kitchenPrinterKind;
  final String? kitchenPrinterAddress;
  final String? kitchenPrinterName;
  final int kitchenPrinterColumns;

  /// Kennungen der Kategorien, die nicht auf den Küchenbon kommen.
  final Set<String> kitchenSkipCategories;

  /// Die Schalter von "Zahlen": Teil bar, Rest Karte; Trinkgeld bei
  /// Kartenzahlung; wer Rabatt geben und wer einen freien Betrag bonieren
  /// darf.
  final bool splitPaymentEnabled;
  final bool cardTipEnabled;
  final FeatureAccess discountAccess;
  final FeatureAccess openAmountAccess;

  /// Die Schalter von Stufe 1b: wer Pfand zurückgeben darf, Gutschein,
  /// Rechnung an Firma und wie der Kunde seinen Beleg bekommt.
  final FeatureAccess depositReturnAccess;
  final bool voucherEnabled;
  final bool invoiceEnabled;
  final ReceiptMode receiptMode;

  /// Stufe 2: Art der Kassa, Zahl der Tische (1 bis 99) und ob nur der Chef
  /// eine bestellte Zeile stornieren darf (sonst alle).
  final RegisterKind registerKind;
  final int tableCount;
  final bool orderCancelChefOnly;

  /// Stufe 3a: die weiteren Stationen (höchstens 3, ohne die Küche), welche
  /// Kategorie zu welcher Station gehört, und ob es Gänge gibt.
  final List<Station> stations;
  final Map<String, String> categoryStations;
  final bool coursesEnabled;

  /// Stufe 3b: die Räume in der Reihenfolge, in der sie angelegt wurden;
  /// leer heißt ohne Räume (die Tische 1 bis [tableCount]).
  final List<Room> rooms;

  /// Stufe 4a: wer einen besetzten Tisch öffnen darf, ob die Kassa nach dem
  /// Bonieren abmeldet und ob Trinkgeld über Karte bar ausgezahlt wird.
  /// Die Vorgaben sind der Stand von 1.15.0.
  final TableAccess tableAccess;
  final bool logoutAfterOrder;
  final bool tipPayoutCash;

  RegisterSettings copyWith({
    bool? cashDrawerEnabled,
    bool? showImages,
    AppThemeMode? themeMode,
    bool? voidRequiresChef,
    PrinterKind? printerKind,
    String? printerAddress,
    String? printerName,
    int? printerColumns,
    bool? printerQrAsImage,
    AppLanguage? language,
    KitchenMode? kitchenMode,
    AppLanguage? kitchenLanguage,
    PrinterKind? kitchenPrinterKind,
    String? kitchenPrinterAddress,
    String? kitchenPrinterName,
    int? kitchenPrinterColumns,
    Set<String>? kitchenSkipCategories,
    bool? splitPaymentEnabled,
    bool? cardTipEnabled,
    FeatureAccess? discountAccess,
    FeatureAccess? openAmountAccess,
    FeatureAccess? depositReturnAccess,
    bool? voucherEnabled,
    bool? invoiceEnabled,
    ReceiptMode? receiptMode,
    RegisterKind? registerKind,
    int? tableCount,
    bool? orderCancelChefOnly,
    List<Station>? stations,
    Map<String, String>? categoryStations,
    bool? coursesEnabled,
    List<Room>? rooms,
    TableAccess? tableAccess,
    bool? logoutAfterOrder,
    bool? tipPayoutCash,
  }) => RegisterSettings(
    cashDrawerEnabled: cashDrawerEnabled ?? this.cashDrawerEnabled,
    showImages: showImages ?? this.showImages,
    themeMode: themeMode ?? this.themeMode,
    voidRequiresChef: voidRequiresChef ?? this.voidRequiresChef,
    printerKind: printerKind ?? this.printerKind,
    printerAddress: printerAddress ?? this.printerAddress,
    printerName: printerName ?? this.printerName,
    printerColumns: printerColumns ?? this.printerColumns,
    printerQrAsImage: printerQrAsImage ?? this.printerQrAsImage,
    language: language ?? this.language,
    kitchenMode: kitchenMode ?? this.kitchenMode,
    kitchenLanguage: kitchenLanguage ?? this.kitchenLanguage,
    kitchenPrinterKind: kitchenPrinterKind ?? this.kitchenPrinterKind,
    kitchenPrinterAddress: kitchenPrinterAddress ?? this.kitchenPrinterAddress,
    kitchenPrinterName: kitchenPrinterName ?? this.kitchenPrinterName,
    kitchenPrinterColumns: kitchenPrinterColumns ?? this.kitchenPrinterColumns,
    kitchenSkipCategories: kitchenSkipCategories ?? this.kitchenSkipCategories,
    splitPaymentEnabled: splitPaymentEnabled ?? this.splitPaymentEnabled,
    cardTipEnabled: cardTipEnabled ?? this.cardTipEnabled,
    discountAccess: discountAccess ?? this.discountAccess,
    openAmountAccess: openAmountAccess ?? this.openAmountAccess,
    depositReturnAccess: depositReturnAccess ?? this.depositReturnAccess,
    voucherEnabled: voucherEnabled ?? this.voucherEnabled,
    invoiceEnabled: invoiceEnabled ?? this.invoiceEnabled,
    receiptMode: receiptMode ?? this.receiptMode,
    registerKind: registerKind ?? this.registerKind,
    tableCount: tableCount ?? this.tableCount,
    orderCancelChefOnly: orderCancelChefOnly ?? this.orderCancelChefOnly,
    stations: stations ?? this.stations,
    categoryStations: categoryStations ?? this.categoryStations,
    coursesEnabled: coursesEnabled ?? this.coursesEnabled,
    rooms: rooms ?? this.rooms,
    tableAccess: tableAccess ?? this.tableAccess,
    logoutAfterOrder: logoutAfterOrder ?? this.logoutAfterOrder,
    tipPayoutCash: tipPayoutCash ?? this.tipPayoutCash,
  );

  /// Kein Drucker mehr: Art `none`, Adresse und Name leer (`copyWith` kann
  /// Werte nicht auf `null` setzen).
  RegisterSettings withoutPrinter() => RegisterSettings(
    cashDrawerEnabled: cashDrawerEnabled,
    showImages: showImages,
    themeMode: themeMode,
    voidRequiresChef: voidRequiresChef,
    printerColumns: printerColumns,
    printerQrAsImage: printerQrAsImage,
    language: language,
    kitchenMode: kitchenMode,
    kitchenLanguage: kitchenLanguage,
    kitchenPrinterKind: kitchenPrinterKind,
    kitchenPrinterAddress: kitchenPrinterAddress,
    kitchenPrinterName: kitchenPrinterName,
    kitchenPrinterColumns: kitchenPrinterColumns,
    kitchenSkipCategories: kitchenSkipCategories,
    splitPaymentEnabled: splitPaymentEnabled,
    cardTipEnabled: cardTipEnabled,
    discountAccess: discountAccess,
    openAmountAccess: openAmountAccess,
    depositReturnAccess: depositReturnAccess,
    voucherEnabled: voucherEnabled,
    invoiceEnabled: invoiceEnabled,
    receiptMode: receiptMode,
    registerKind: registerKind,
    tableCount: tableCount,
    orderCancelChefOnly: orderCancelChefOnly,
    stations: stations,
    categoryStations: categoryStations,
    coursesEnabled: coursesEnabled,
    rooms: rooms,
    tableAccess: tableAccess,
    logoutAfterOrder: logoutAfterOrder,
    tipPayoutCash: tipPayoutCash,
  );

  /// Kein Küchendrucker mehr: Art `none`, Adresse und Name leer.
  RegisterSettings withoutKitchenPrinter() => RegisterSettings(
    cashDrawerEnabled: cashDrawerEnabled,
    showImages: showImages,
    themeMode: themeMode,
    voidRequiresChef: voidRequiresChef,
    printerKind: printerKind,
    printerAddress: printerAddress,
    printerName: printerName,
    printerColumns: printerColumns,
    printerQrAsImage: printerQrAsImage,
    language: language,
    kitchenMode: kitchenMode,
    kitchenLanguage: kitchenLanguage,
    kitchenPrinterColumns: kitchenPrinterColumns,
    kitchenSkipCategories: kitchenSkipCategories,
    splitPaymentEnabled: splitPaymentEnabled,
    cardTipEnabled: cardTipEnabled,
    discountAccess: discountAccess,
    openAmountAccess: openAmountAccess,
    depositReturnAccess: depositReturnAccess,
    voucherEnabled: voucherEnabled,
    invoiceEnabled: invoiceEnabled,
    receiptMode: receiptMode,
    registerKind: registerKind,
    tableCount: tableCount,
    orderCancelChefOnly: orderCancelChefOnly,
    stations: stations,
    categoryStations: categoryStations,
    coursesEnabled: coursesEnabled,
    rooms: rooms,
    tableAccess: tableAccess,
    logoutAfterOrder: logoutAfterOrder,
    tipPayoutCash: tipPayoutCash,
  );
}

/// [SettingsRepository.removeStation] scheitert, weil eine Bestellung offen
/// ist.
class StationInUse implements Exception {
  const StationInUse(this.openOrders);

  /// Wie viele Bestellungen offen sind.
  final int openOrders;

  @override
  String toString() =>
      'StationInUse: $openOrders offene Bestellungen, die Station bleibt.';
}

/// [SettingsRepository.removeRoom] scheitert, weil im Raum Bestellungen
/// offen sind.
class RoomInUse implements Exception {
  const RoomInUse(this.open);

  /// Wie viele offene Bestellungen im Raum liegen.
  final int open;

  @override
  String toString() => 'RoomInUse: $open offene Bestellungen, der Raum bleibt.';
}

class SettingsRepository {
  SettingsRepository(this._db);

  final KassaDatabase _db;

  /// Gibt zuerst den aktuellen Stand und danach nach jedem Speichern den neuen.
  Stream<RegisterSettings> watch() => (_db.select(
    _db.settingsRows,
  )..where((t) => t.id.equals(1))).watchSingleOrNull().map(_toSettings);

  Future<RegisterSettings> current() async => _toSettings(await _row());

  /// Legt die Zeile der Einstellungen mit der Art [kind] an, wenn es sie noch
  /// nicht gibt (neue Installation der Gastrokasse, 1.23.0). Sonst nichts.
  Future<void> initRegisterKind(RegisterKind kind) => _db
      .into(_db.settingsRows)
      .insert(
        SettingsRowsCompanion(
          id: const Value(1),
          registerKind: Value(kind.name),
        ),
        mode: InsertMode.insertOrIgnore,
      );

  Future<void> save(RegisterSettings s) => _db
      .into(_db.settingsRows)
      .insertOnConflictUpdate(
        SettingsRowsCompanion(
          id: const Value(1),
          cashDrawerEnabled: Value(s.cashDrawerEnabled),
          showImages: Value(s.showImages),
          themeMode: Value(s.themeMode.name),
          voidRequiresChef: Value(s.voidRequiresChef),
          printerKind: Value(s.printerKind.name),
          printerAddress: Value(s.printerAddress),
          printerName: Value(s.printerName),
          printerColumns: Value(s.printerColumns),
          printerQrAsImage: Value(s.printerQrAsImage),
          language: Value(s.language.name),
          kitchenMode: Value(s.kitchenMode.name),
          kitchenLanguage: Value(s.kitchenLanguage.name),
          kitchenPrinterKind: Value(s.kitchenPrinterKind.name),
          kitchenPrinterAddress: Value(s.kitchenPrinterAddress),
          kitchenPrinterName: Value(s.kitchenPrinterName),
          kitchenPrinterColumns: Value(s.kitchenPrinterColumns),
          kitchenSkipCategories: Value(
            jsonEncode((s.kitchenSkipCategories.toList()..sort())),
          ),
          splitPayment: Value(s.splitPaymentEnabled),
          cardTip: Value(s.cardTipEnabled),
          discountAccess: Value(s.discountAccess.name),
          openAmountAccess: Value(s.openAmountAccess.name),
          depositReturnAccess: Value(s.depositReturnAccess.name),
          voucher: Value(s.voucherEnabled),
          invoice: Value(s.invoiceEnabled),
          receiptMode: Value(s.receiptMode.name),
          registerKind: Value(s.registerKind.name),
          tableCount: Value(s.tableCount.clamp(minTableCount, maxTableCount)),
          orderCancelChefOnly: Value(s.orderCancelChefOnly),
          stations: Value(encodeStations(s.stations)),
          categoryStations: Value(
            encodeCategoryStations(
              s.categoryStations,
              cleanStations(s.stations),
            ),
          ),
          courses: Value(s.coursesEnabled),
          rooms: Value(encodeRooms(s.rooms)),
          tableAccess: Value(s.tableAccess.wire),
          logoutAfterOrder: Value(s.logoutAfterOrder),
          tipPayoutCash: Value(s.tipPayoutCash),
        ),
      );

  /// Entfernt die weitere Station [key]: Sie fällt aus `stations`, ihre
  /// Kategorien aus `categoryStations` (sie gehören danach wieder zur Küche),
  /// und ihre Zettel, die noch fehlen (`pending`, `failed`), werden
  /// `hidden`. Alles in einer Transaktion. Ist eine Bestellung offen, wirft
  /// sie [StationInUse] und ändert nichts. Ein unbekannter Schlüssel und die
  /// Küche ändern nichts.
  Future<void> removeStation(String key) => _db.transaction(() async {
    final open = await _db
        .customSelect(
          "SELECT COUNT(*) AS c FROM orders WHERE state = 'open'",
          readsFrom: {_db.orderRows},
        )
        .getSingle();
    final count = open.read<int>('c');
    if (count > 0) throw StationInUse(count);
    final s = await current();
    if (!s.stations.any((x) => x.key == key)) return;
    final remaining = [
      for (final x in s.stations)
        if (x.key != key) x,
    ];
    await save(
      s.copyWith(
        stations: remaining,
        categoryStations: cleanCategoryStations(s.categoryStations, remaining),
      ),
    );
    await (_db.update(_db.kitchenSlipRows)..where(
          (t) =>
              t.station.equals(key) &
              t.state.isIn([
                KitchenSlipState.pending.name,
                KitchenSlipState.failed.name,
              ]),
        ))
        .write(
          KitchenSlipRowsCompanion(state: Value(KitchenSlipState.hidden.name)),
        );
  });

  /// Die Nummern der Tische mit offener Bestellung.
  Future<Set<int>> _openTables() async {
    final rows = await _db
        .customSelect(
          'SELECT number FROM orders '
          "WHERE kind = 'table' AND state = 'open'",
          readsFrom: {_db.orderRows},
        )
        .get();
    return {for (final r in rows) r.read<int>('number')};
  }

  /// Legt den Raum [key] an ([proposeRoom]). `false`, wenn es nicht geht.
  /// Liest die Einstellungen und die offenen Tische in einer Transaktion neu.
  Future<bool> addRoom(String key) => _db.transaction(() async {
    final s = await current();
    final room = proposeRoom(
      s.tableLayout.rooms,
      key,
      tableCount: s.tableCount,
    );
    if (room == null) return false;
    await save(s.copyWith(rooms: [...s.tableLayout.rooms, room]));
    return true;
  });

  /// Setzt den Bereich des Raums [key] ([canSetRoomRange]; Plätze außerhalb
  /// fallen weg). `false`, wenn es nicht geht; dann ändert sich nichts.
  Future<bool> setRoomRange(
    String key, {
    required int first,
    required int count,
  }) => _db.transaction(() async {
    final s = await current();
    final rooms = s.tableLayout.rooms;
    if (!canSetRoomRange(
      rooms,
      key,
      first: first,
      count: count,
      occupied: await _openTables(),
    )) {
      return false;
    }
    await save(
      s.copyWith(
        rooms: [
          for (final r in rooms)
            if (r.key == key) withRange(r, first: first, count: count) else r,
        ],
      ),
    );
    return true;
  });

  /// Entfernt den Raum [key]. Liegt eine offene Bestellung in seinem Bereich,
  /// wirft sie [RoomInUse] und ändert nichts. Ein unbekannter Raum ändert
  /// nichts. Beim letzten Raum wird `tableCount` seine höchste Nummer.
  Future<void> removeRoom(String key) => _db.transaction(() async {
    final s = await current();
    final rooms = s.tableLayout.rooms;
    final room = rooms.where((r) => r.key == key).firstOrNull;
    if (room == null) return;
    final open = [
      for (final n in await _openTables())
        if (room.contains(n)) n,
    ];
    if (open.isNotEmpty) throw RoomInUse(open.length);
    final remaining = [
      for (final r in rooms)
        if (r.key != key) r,
    ];
    await save(
      s.copyWith(
        rooms: remaining,
        tableCount: remaining.isEmpty ? room.last.clamp(1, 99) : null,
      ),
    );
  });

  /// Setzt [table] im Plan des Raums [roomKey] auf [place]; `null` nimmt ihn
  /// aus dem Plan. `false`, wenn der Platz nicht passt ([canPlace]) oder es
  /// den Raum nicht gibt.
  Future<bool> placeTable(String roomKey, int table, TablePlace? place) =>
      _db.transaction(() async {
        final s = await current();
        final rooms = s.tableLayout.rooms;
        final room = rooms.where((r) => r.key == roomKey).firstOrNull;
        if (room == null) return false;
        if (place != null && !canPlace(room, table, place)) return false;
        final plan = {...room.plan};
        if (place == null) {
          plan.remove(table);
        } else {
          plan[table] = place;
        }
        await save(
          s.copyWith(
            rooms: [
              for (final r in rooms)
                if (r.key == roomKey) r.copyWith(plan: plan) else r,
            ],
          ),
        );
        return true;
      });

  Future<String?> readDraft() async => (await _row())?.receiptDraft;

  /// Die Rolle des Geräts (Stufe 4b-1); ohne Zeile [DeviceRole.register].
  Future<DeviceRole> deviceRole() async =>
      DeviceRole.fromWire((await _row())?.deviceRole);

  /// Zuerst die Rolle, danach jede Änderung (gleiche nur einmal).
  Stream<DeviceRole> watchDeviceRole() =>
      (_db.select(_db.settingsRows)..where((t) => t.id.equals(1)))
          .watchSingleOrNull()
          .map((r) => DeviceRole.fromWire(r?.deviceRole))
          .distinct();

  /// Macht dieses Gerät zum Handgerät Nummer [number] der Kassa
  /// [registerName] an [registerAddress].
  Future<void> becomeHandheld({
    required String registerName,
    required String registerAddress,
    required int number,
  }) => _db
      .into(_db.settingsRows)
      .insertOnConflictUpdate(
        SettingsRowsCompanion(
          id: const Value(1),
          deviceRole: Value(DeviceRole.handheld.wire),
          registerName: Value(registerName),
          registerAddress: Value(registerAddress),
          handheldNumber: Value(number),
        ),
      );

  /// Die zuletzt bekannte Adresse der Kassa (am Handgerät).
  Future<void> setRegisterAddress(String address) => _db
      .into(_db.settingsRows)
      .insertOnConflictUpdate(
        SettingsRowsCompanion(
          id: const Value(1),
          registerAddress: Value(address),
        ),
      );

  /// Die Kassa dieses Handgeräts und seine Nummer; null, wenn das Gerät
  /// kein Handgerät ist oder ein Teil fehlt.
  Future<({String name, String address, int number})?> handheldLink() async {
    final r = await _row();
    if (r == null || DeviceRole.fromWire(r.deviceRole) != DeviceRole.handheld) {
      return null;
    }
    final name = r.registerName;
    final address = r.registerAddress;
    final number = r.handheldNumber;
    if (name == null || address == null || number == null) return null;
    return (name: name, address: address, number: number);
  }

  /// `null` löscht den Entwurf.
  Future<void> writeDraft(String? json) async {
    await _db
        .into(_db.settingsRows)
        .insertOnConflictUpdate(
          SettingsRowsCompanion(id: const Value(1), receiptDraft: Value(json)),
        );
  }

  Future<SettingsRow?> _row() => (_db.select(
    _db.settingsRows,
  )..where((t) => t.id.equals(1))).getSingleOrNull();

  RegisterSettings _toSettings(SettingsRow? r) => r == null
      ? const RegisterSettings()
      : RegisterSettings(
          cashDrawerEnabled: r.cashDrawerEnabled,
          showImages: r.showImages,
          themeMode: enumByNameOr(
            AppThemeMode.values,
            r.themeMode,
            AppThemeMode.system,
          ),
          voidRequiresChef: r.voidRequiresChef,
          printerKind: enumByNameOr(
            PrinterKind.values,
            r.printerKind,
            PrinterKind.none,
          ),
          printerAddress: r.printerAddress,
          printerName: r.printerName,
          printerColumns: r.printerColumns,
          printerQrAsImage: r.printerQrAsImage,
          language: AppLanguage.byCode(r.language),
          kitchenMode: enumByNameOr(
            KitchenMode.values,
            r.kitchenMode,
            KitchenMode.off,
          ),
          kitchenLanguage: AppLanguage.byCode(r.kitchenLanguage),
          kitchenPrinterKind: enumByNameOr(
            PrinterKind.values,
            r.kitchenPrinterKind,
            PrinterKind.none,
          ),
          kitchenPrinterAddress: r.kitchenPrinterAddress,
          kitchenPrinterName: r.kitchenPrinterName,
          kitchenPrinterColumns: r.kitchenPrinterColumns,
          kitchenSkipCategories: _skipCategories(r.kitchenSkipCategories),
          splitPaymentEnabled: r.splitPayment,
          cardTipEnabled: r.cardTip,
          discountAccess: enumByNameOr(
            FeatureAccess.values,
            r.discountAccess,
            FeatureAccess.off,
          ),
          openAmountAccess: enumByNameOr(
            FeatureAccess.values,
            r.openAmountAccess,
            FeatureAccess.off,
          ),
          depositReturnAccess: enumByNameOr(
            FeatureAccess.values,
            r.depositReturnAccess,
            FeatureAccess.off,
          ),
          voucherEnabled: r.voucher,
          invoiceEnabled: r.invoice,
          receiptMode: enumByNameOr(
            ReceiptMode.values,
            r.receiptMode,
            ReceiptMode.alwaysPrint,
          ),
          registerKind: enumByNameOr(
            RegisterKind.values,
            r.registerKind,
            RegisterKind.imbiss,
          ),
          tableCount: r.tableCount,
          orderCancelChefOnly: r.orderCancelChefOnly,
          stations: decodeStations(r.stations),
          categoryStations: decodeCategoryStations(r.categoryStations),
          coursesEnabled: r.courses,
          rooms: decodeRooms(r.rooms),
          tableAccess: TableAccess.fromWire(r.tableAccess),
          logoutAfterOrder: r.logoutAfterOrder,
          tipPayoutCash: r.tipPayoutCash,
        );

  /// Kaputtes JSON oder etwas anderes als eine Liste: leere Menge.
  static Set<String> _skipCategories(String json) {
    try {
      final decoded = jsonDecode(json);
      if (decoded is List) return {...decoded.whereType<String>()};
    } on FormatException {
      // fällt auf die leere Menge zurück
    }
    return const {};
  }
}
