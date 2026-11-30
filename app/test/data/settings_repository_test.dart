import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/data/station_settings.dart';
import 'package:kassa/domain/station.dart';
import 'package:kassa/domain/feature_access.dart';
import 'package:kassa/domain/room.dart';
import 'package:kassa/domain/staff.dart';

void main() {
  late KassaDatabase db;
  late SettingsRepository settings;

  setUp(() {
    db = KassaDatabase(NativeDatabase.memory());
    settings = SettingsRepository(db);
  });
  tearDown(() => db.close());

  test('Voreinstellungen und Speichern', () async {
    final s = await settings.current();
    expect(
      (s.cashDrawerEnabled, s.showImages, s.themeMode, s.voidRequiresChef),
      (true, false, AppThemeMode.system, false),
    );
    await settings.save(s.copyWith(cashDrawerEnabled: false));
    expect((await settings.current()).cashDrawerEnabled, isFalse);
  });

  test('alle Felder werden gespeichert', () async {
    await settings.save(
      const RegisterSettings(
        cashDrawerEnabled: false,
        showImages: true,
        themeMode: AppThemeMode.dark,
        voidRequiresChef: true,
      ),
    );
    final s = await settings.current();
    expect(
      (s.cashDrawerEnabled, s.showImages, s.themeMode, s.voidRequiresChef),
      (false, true, AppThemeMode.dark, true),
    );
  });

  test('Sprache und Küchenbon: Vorgaben', () async {
    final s = await settings.current();
    expect(s.language, AppLanguage.de);
    expect(s.kitchenMode, KitchenMode.off);
    expect(s.kitchenLanguage, AppLanguage.de);
    expect(s.kitchenPrinterKind, PrinterKind.none);
    expect(s.kitchenPrinterAddress, isNull);
    expect(s.kitchenPrinterName, isNull);
    expect(s.kitchenPrinterColumns, 48);
    expect(s.kitchenSkipCategories, isEmpty);
  });

  test('Sprache und Küchenbon: alle Felder werden gespeichert', () async {
    await settings.save(
      const RegisterSettings(
        language: AppLanguage.ar,
        kitchenMode: KitchenMode.kitchenPrinter,
        kitchenLanguage: AppLanguage.tr,
        kitchenPrinterKind: PrinterKind.network,
        kitchenPrinterAddress: '192.168.1.60:9100',
        kitchenPrinterName: 'Küche',
        kitchenPrinterColumns: 32,
        kitchenSkipCategories: {'getraenke', 'dessert'},
      ),
    );
    final s = await settings.current();
    expect(s.language, AppLanguage.ar);
    expect(s.kitchenMode, KitchenMode.kitchenPrinter);
    expect(s.kitchenLanguage, AppLanguage.tr);
    expect(s.kitchenPrinterKind, PrinterKind.network);
    expect(s.kitchenPrinterAddress, '192.168.1.60:9100');
    expect(s.kitchenPrinterName, 'Küche');
    expect(s.kitchenPrinterColumns, 32);
    expect(s.kitchenSkipCategories, {'getraenke', 'dessert'});
  });

  test('withoutKitchenPrinter lässt den Rest stehen', () {
    final s = const RegisterSettings(
      language: AppLanguage.en,
      kitchenMode: KitchenMode.kitchenPrinter,
      kitchenPrinterKind: PrinterKind.usb,
      kitchenPrinterAddress: 'x',
      kitchenPrinterName: 'y',
      kitchenPrinterColumns: 42,
      kitchenSkipCategories: {'a'},
      printerKind: PrinterKind.network,
      printerAddress: 'z',
    ).withoutKitchenPrinter();
    expect(s.kitchenPrinterKind, PrinterKind.none);
    expect(s.kitchenPrinterAddress, isNull);
    expect(s.kitchenPrinterName, isNull);
    expect(s.kitchenPrinterColumns, 42);
    expect(s.kitchenMode, KitchenMode.kitchenPrinter);
    expect(s.kitchenSkipCategories, {'a'});
    expect(s.language, AppLanguage.en);
    expect(s.printerKind, PrinterKind.network);
    expect(s.printerAddress, 'z');
  });

  test('unbekannter Text und kaputtes JSON geben die Vorgaben', () async {
    await settings.save(const RegisterSettings());
    Future<void> set(String sql) => db.customStatement(sql);
    await set(
      "UPDATE settings SET language = 'xx', kitchen_mode = 'bogus', "
      "kitchen_language = '', kitchen_printer_kind = 'laser', "
      "kitchen_skip_categories = '{kaputt'",
    );
    var s = await settings.current();
    expect(s.language, AppLanguage.de);
    expect(s.kitchenMode, KitchenMode.off);
    expect(s.kitchenLanguage, AppLanguage.de);
    expect(s.kitchenPrinterKind, PrinterKind.none);
    expect(s.kitchenSkipCategories, isEmpty);
    // Gültiges JSON, aber keine Liste von Texten.
    await set("UPDATE settings SET kitchen_skip_categories = '{\"a\":1}'");
    s = await settings.current();
    expect(s.kitchenSkipCategories, isEmpty);
    await set("UPDATE settings SET kitchen_skip_categories = '[\"a\", 3]'");
    s = await settings.current();
    expect(s.kitchenSkipCategories, {'a'});
  });

  test('watch gibt zuerst den Stand und danach jede Änderung', () async {
    final emitted = expectLater(
      settings.watch().map((s) => s.showImages),
      emitsInOrder([false, true, false]),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await settings.save(const RegisterSettings(showImages: true));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await settings.save(const RegisterSettings());
    await emitted;
  });

  test(
    'Entwurf schreiben, lesen und löschen; Speichern lässt ihn stehen',
    () async {
      expect(await settings.readDraft(), isNull);
      await settings.writeDraft('{"lines":[]}');
      expect(await settings.readDraft(), '{"lines":[]}');
      await settings.save(const RegisterSettings(showImages: true));
      expect(await settings.readDraft(), '{"lines":[]}');
      await settings.writeDraft(null);
      expect(await settings.readDraft(), isNull);
    },
  );

  test(
    'Drucker-Einstellungen werden gespeichert, withoutPrinter leert sie',
    () async {
      await settings.save(
        const RegisterSettings(
          printerKind: PrinterKind.network,
          printerAddress: '192.168.1.50:9100',
          printerName: 'Bondrucker',
          printerColumns: 42,
        ),
      );
      final s = await settings.current();
      expect(
        (s.printerKind, s.printerAddress, s.printerName, s.printerColumns),
        (PrinterKind.network, '192.168.1.50:9100', 'Bondrucker', 42),
      );
      final leer = s.withoutPrinter();
      expect(
        (
          leer.printerKind,
          leer.printerAddress,
          leer.printerName,
          leer.printerColumns,
        ),
        (PrinterKind.none, null, null, 42),
      );
      await settings.save(leer);
      final back = await settings.current();
      expect(
        (back.printerKind, back.printerAddress, back.printerName),
        (PrinterKind.none, null, null),
      );
    },
  );

  test('QR-Code als Bild: Vorgabe falsch, wird gespeichert und bleibt ohne Drucker', () async {
    expect((await settings.current()).printerQrAsImage, isFalse);
    await settings.save(
      const RegisterSettings(
        printerKind: PrinterKind.usb,
        printerQrAsImage: true,
      ),
    );
    final s = await settings.current();
    expect(s.printerQrAsImage, isTrue);
    expect(s.copyWith(printerColumns: 32).printerQrAsImage, isTrue);
    expect(s.copyWith(printerQrAsImage: false).printerQrAsImage, isFalse);
    expect(s.withoutPrinter().printerQrAsImage, isTrue);
  });

  test('die vier Schalter: speichern und lesen', () async {
    var s = await settings.current();
    expect(
      (
        s.splitPaymentEnabled,
        s.cardTipEnabled,
        s.discountAccess,
        s.openAmountAccess,
      ),
      (false, false, FeatureAccess.off, FeatureAccess.off),
    );
    await settings.save(
      s.copyWith(
        splitPaymentEnabled: true,
        cardTipEnabled: true,
        discountAccess: FeatureAccess.chefOnly,
        openAmountAccess: FeatureAccess.all,
      ),
    );
    s = await settings.current();
    expect(
      (
        s.splitPaymentEnabled,
        s.cardTipEnabled,
        s.discountAccess,
        s.openAmountAccess,
      ),
      (true, true, FeatureAccess.chefOnly, FeatureAccess.all),
    );
    final row = await db.select(db.settingsRows).getSingle();
    expect((row.discountAccess, row.openAmountAccess), ('chefOnly', 'all'));
    // withoutPrinter und withoutKitchenPrinter reichen sie durch.
    for (final t in [s.withoutPrinter(), s.withoutKitchenPrinter()]) {
      expect(
        (
          t.splitPaymentEnabled,
          t.cardTipEnabled,
          t.discountAccess,
          t.openAmountAccess,
        ),
        (true, true, FeatureAccess.chefOnly, FeatureAccess.all),
      );
    }
    expect(
      s.copyWith(printerColumns: 32).discountAccess,
      FeatureAccess.chefOnly,
    );
  });

  test('neue Schalter: Vorgaben aus, speichern und lesen', () async {
    var s = await settings.current();
    expect(
      (
        s.depositReturnAccess,
        s.voucherEnabled,
        s.invoiceEnabled,
        s.receiptMode,
      ),
      (FeatureAccess.off, false, false, ReceiptMode.alwaysPrint),
    );
    // Auch eine gespeicherte Zeile trägt die Vorgaben der Datenbank.
    await settings.save(const RegisterSettings());
    final empty = await db.select(db.settingsRows).getSingle();
    expect(
      (
        empty.depositReturnAccess,
        empty.voucher,
        empty.invoice,
        empty.receiptMode,
      ),
      ('off', false, false, 'alwaysPrint'),
    );
    await settings.save(
      s.copyWith(
        depositReturnAccess: FeatureAccess.chefOnly,
        voucherEnabled: true,
        invoiceEnabled: true,
        receiptMode: ReceiptMode.digitalOnRequest,
      ),
    );
    s = await settings.current();
    expect(
      (
        s.depositReturnAccess,
        s.voucherEnabled,
        s.invoiceEnabled,
        s.receiptMode,
      ),
      (FeatureAccess.chefOnly, true, true, ReceiptMode.digitalOnRequest),
    );
    final row = await db.select(db.settingsRows).getSingle();
    expect(
      (row.depositReturnAccess, row.voucher, row.invoice, row.receiptMode),
      ('chefOnly', true, true, 'digitalOnRequest'),
    );
    // withoutPrinter, withoutKitchenPrinter und copyWith reichen sie durch.
    for (final t in [
      s.withoutPrinter(),
      s.withoutKitchenPrinter(),
      s.copyWith(printerColumns: 32),
    ]) {
      expect(
        (
          t.depositReturnAccess,
          t.voucherEnabled,
          t.invoiceEnabled,
          t.receiptMode,
        ),
        (FeatureAccess.chefOnly, true, true, ReceiptMode.digitalOnRequest),
      );
    }
  });

  test('unbekannter Text in deposit_return_access und receipt_mode gibt die '
      'Vorgabe', () async {
    await settings.save(
      const RegisterSettings(
        depositReturnAccess: FeatureAccess.all,
        receiptMode: ReceiptMode.printAndDigital,
      ),
    );
    await db.customStatement(
      "UPDATE settings SET deposit_return_access = 'bogus', receipt_mode = ''",
    );
    final s = await settings.current();
    expect(s.depositReturnAccess, FeatureAccess.off);
    expect(s.receiptMode, ReceiptMode.alwaysPrint);
  });

  test('unbekannter Text in discount_access gibt off', () async {
    await settings.save(
      const RegisterSettings(
        discountAccess: FeatureAccess.all,
        openAmountAccess: FeatureAccess.all,
      ),
    );
    await db.customStatement(
      "UPDATE settings SET discount_access = 'bogus', open_amount_access = ''",
    );
    final s = await settings.current();
    expect(s.discountAccess, FeatureAccess.off);
    expect(s.openAmountAccess, FeatureAccess.off);
  });

  group('FeatureAccess.allows', () {
    const anna = Staff(id: 'staff-anna', name: 'Anna', role: StaffRole.staff);
    const chef = Staff(id: 'staff-chef', name: 'Chef', role: StaffRole.chef);

    test('off: nie', () {
      expect(
        [
          for (final p in [anna, chef, null]) FeatureAccess.off.allows(p),
        ],
        [false, false, false],
      );
    });

    test('all: Anna und Chef, ohne Anmeldung nie', () {
      expect(
        [
          for (final p in [anna, chef, null]) FeatureAccess.all.allows(p),
        ],
        [true, true, false],
      );
    });

    test('chefOnly: nur der Chef', () {
      expect(
        [
          for (final p in [anna, chef, null]) FeatureAccess.chefOnly.allows(p),
        ],
        [false, true, false],
      );
    });
  });

  group('Art der Kassa (Stufe 2)', () {
    test('Art der Kassa: Vorgabe Imbiss, 12 Tische, alle stornieren; '
        'speichern und lesen', () async {
      final s = await settings.current();
      expect(
        (s.registerKind, s.tableCount, s.orderCancelChefOnly),
        (RegisterKind.imbiss, 12, false),
      );
      await settings.save(
        s.copyWith(
          registerKind: RegisterKind.restaurant,
          tableCount: 30,
          orderCancelChefOnly: true,
        ),
      );
      final back = await settings.current();
      expect(
        (back.registerKind, back.tableCount, back.orderCancelChefOnly),
        (RegisterKind.restaurant, 30, true),
      );
    });

    test('tableCount außerhalb 1 bis 99 wird beim Speichern auf die Grenze '
        'gesetzt', () async {
      final s = await settings.current();
      await settings.save(s.copyWith(tableCount: 0));
      expect((await settings.current()).tableCount, 1);
      await settings.save(s.copyWith(tableCount: -5));
      expect((await settings.current()).tableCount, 1);
      await settings.save(s.copyWith(tableCount: 100));
      expect((await settings.current()).tableCount, 99);
      await settings.save(s.copyWith(tableCount: 99));
      expect((await settings.current()).tableCount, 99);
      await settings.save(s.copyWith(tableCount: 1));
      expect((await settings.current()).tableCount, 1);
    });

    test('withoutPrinter und withoutKitchenPrinter reichen die neuen Felder '
        'durch', () {
      const s = RegisterSettings(
        registerKind: RegisterKind.restaurant,
        tableCount: 7,
        orderCancelChefOnly: true,
      );
      for (final t in [s.withoutPrinter(), s.withoutKitchenPrinter()]) {
        expect(
          (t.registerKind, t.tableCount, t.orderCancelChefOnly),
          (RegisterKind.restaurant, 7, true),
        );
      }
    });

    test(
      'eine unbekannte Art in der Datenbank liest sich als Imbiss',
      () async {
        await settings.save(const RegisterSettings());
        await db.customStatement("UPDATE settings SET register_kind = 'xyz'");
        expect((await settings.current()).registerKind, RegisterKind.imbiss);
      },
    );
  });
  group('Stationen und Gänge (Stufe 3a)', () {
    test('Stationen: Vorgabe leer; Bar mit eigenem Drucker und Sushi am '
        'Bondrucker speichern und lesen, Reihenfolge bleibt', () async {
      final s = await settings.current();
      expect(s.stations, isEmpty);
      expect(s.categoryStations, isEmpty);
      await settings.save(
        s.copyWith(
          stations: const [
            Station(key: 'sushi', language: AppLanguage.ar),
            Station(
              key: 'bar',
              ownPrinter: true,
              printerKind: PrinterKind.network,
              printerAddress: '192.0.2.8:9100',
              printerName: 'Bar',
              printerColumns: 32,
              language: AppLanguage.en,
            ),
          ],
          categoryStations: const {'getraenke': 'bar', 'sushi-rollen': 'sushi'},
        ),
      );
      final back = await settings.current();
      expect([for (final st in back.stations) st.key], ['sushi', 'bar']);
      expect(back.stations.first.ownPrinter, isFalse);
      expect(back.stations.first.language, AppLanguage.ar);
      final bar = back.station('bar')!;
      expect(
        (
          bar.ownPrinter,
          bar.printerKind,
          bar.printerAddress,
          bar.printerName,
          bar.printerColumns,
          bar.language,
        ),
        (
          true,
          PrinterKind.network,
          '192.0.2.8:9100',
          'Bar',
          32,
          AppLanguage.en,
        ),
      );
      expect(back.categoryStations, {
        'getraenke': 'bar',
        'sushi-rollen': 'sushi',
      });
      // Gespeichert als JSON-Liste, das Objekt mit sortierten Schlüsseln.
      final row =
          (await db
                  .customSelect(
                    'SELECT stations, category_stations FROM settings',
                  )
                  .getSingle())
              .data;
      expect(
        row['category_stations'],
        '{"getraenke":"bar","sushi-rollen":"sushi"}',
      );
      expect(row['stations'], startsWith('[{"key":"sushi"'));
    });

    test('eine vierte weitere Station, ein doppelter und ein unbekannter '
        'Schlüssel fallen beim Speichern weg', () async {
      final s = await settings.current();
      await settings.save(
        s.copyWith(
          stations: const [
            Station(key: 'bar'),
            Station(key: 'bar', ownPrinter: true),
            Station(key: 'keller'),
            Station(key: 'grill'),
            Station(key: 'pizza'),
            Station(key: 'sushi'),
          ],
        ),
      );
      final back = await settings.current();
      expect(
        [for (final st in back.stations) st.key],
        ['bar', 'grill', 'pizza'],
      );
      // Der erste Eintrag zu einem Schlüssel gilt.
      expect(back.station('bar')!.ownPrinter, isFalse);
      expect(maxStations - 1, 3);
    });

    test('categoryStations: Eintrag für eine Station, die es nicht gibt, '
        'fällt beim Speichern weg', () async {
      final s = await settings.current();
      await settings.save(
        s.copyWith(
          stations: const [Station(key: 'bar')],
          categoryStations: const {
            'getraenke': 'bar',
            'pizzen': 'pizza',
            'suppen': 'kitchen',
          },
        ),
      );
      expect((await settings.current()).categoryStations, {'getraenke': 'bar'});
    });

    test('unlesbares JSON in stations oder category_stations ergibt die '
        'Vorgabe und wirft nicht', () async {
      await settings.save(const RegisterSettings());
      for (final bad in const ['', 'kaputt', '{', '42', 'null', '"x"']) {
        await db.customStatement(
          'UPDATE settings SET stations = ?, category_stations = ?',
          [bad, bad],
        );
        final s = await settings.current();
        expect(s.stations, isEmpty, reason: bad);
        expect(s.categoryStations, isEmpty, reason: bad);
      }
      // Eine Liste mit Unlesbarem behält das Lesbare.
      await db.customStatement(
        'UPDATE settings SET stations = ?, category_stations = ?',
        ['[1, {"key":"bar"}, {"key":"keller"}, "x"]', '{"a":"bar","b":7}'],
      );
      final s = await settings.current();
      expect([for (final st in s.stations) st.key], ['bar']);
      expect(s.categoryStations, {'a': 'bar'});
    });

    test('Gänge: Vorgabe aus; speichern und lesen', () async {
      final s = await settings.current();
      expect(s.coursesEnabled, isFalse);
      await settings.save(s.copyWith(coursesEnabled: true));
      expect((await settings.current()).coursesEnabled, isTrue);
      await settings.save(s.copyWith(coursesEnabled: false));
      expect((await settings.current()).coursesEnabled, isFalse);
    });

    test('withoutPrinter und withoutKitchenPrinter reichen die neuen Felder '
        'durch', () {
      const s = RegisterSettings(
        stations: [Station(key: 'bar')],
        categoryStations: {'getraenke': 'bar'},
        coursesEnabled: true,
      );
      for (final t in [s.withoutPrinter(), s.withoutKitchenPrinter()]) {
        expect(t.stations, s.stations);
        expect(t.categoryStations, s.categoryStations);
        expect(t.coursesEnabled, isTrue);
      }
    });
  });

  group('Räume (Stufe 3b)', () {
    const lokal = Room(
      key: 'lokal',
      first: 1,
      count: 12,
      plan: {
        1: TablePlace(x: 0, y: 0),
        2: TablePlace(x: 2, y: 0, shape: TableShape.round),
        3: TablePlace(x: 4, y: 0, shape: TableShape.wide),
        4: TablePlace(x: 0, y: 2, shape: TableShape.tall),
      },
    );
    const gastgarten = Room(key: 'gastgarten', first: 20, count: 8);

    test('Räume: Vorgabe leer; Lokal mit Plan und Gastgarten speichern und '
        'lesen', () async {
      expect((await settings.current()).rooms, isEmpty);
      expect(const RegisterSettings().rooms, isEmpty);
      await settings.save(const RegisterSettings());
      expect((await settings.current()).rooms, isEmpty);
      expect(
        (await db.customSelect('SELECT rooms FROM settings').getSingle())
            .read<String>('rooms'),
        '[]',
      );
      final s = await settings.current();
      await settings.save(s.copyWith(rooms: const [lokal, gastgarten]));
      expect((await settings.current()).rooms, const [lokal, gastgarten]);
      // Gespeichert wird die Liste nach cleanRooms: ein doppelter Raum fällt
      // weg.
      await settings.save(
        s.copyWith(
          rooms: const [
            gastgarten,
            lokal,
            Room(key: 'lokal', first: 40, count: 2),
          ],
        ),
      );
      expect((await settings.current()).rooms, const [gastgarten, lokal]);
      // Die übrigen Felder bleiben.
      expect((await settings.current()).tableCount, s.tableCount);
    });

    test('unlesbares JSON in rooms ergibt die Vorgabe und wirft '
        'nicht', () async {
      await settings.save(const RegisterSettings());
      for (final bad in const [
        '',
        'kaputt',
        '{',
        '[1,2]',
        '["lokal"]',
        'null',
      ]) {
        await db.customStatement('UPDATE settings SET rooms = ?', [bad]);
        expect((await settings.current()).rooms, isEmpty, reason: bad);
      }
      // Eine Liste mit Unlesbarem behält das Lesbare.
      await db.customStatement('UPDATE settings SET rooms = ?', [
        '[1, {"key":"bar","first":30,"count":2}, {"key":"dach","first":1,'
            '"count":2}, "x"]',
      ]);
      expect((await settings.current()).rooms, const [
        Room(key: 'bar', first: 30, count: 2),
      ]);
    });

    test('withoutPrinter und withoutKitchenPrinter reichen die Räume '
        'durch', () {
      const s = RegisterSettings(rooms: [lokal, gastgarten]);
      for (final t in [s.withoutPrinter(), s.withoutKitchenPrinter()]) {
        expect(t.rooms, s.rooms);
      }
      expect(s.copyWith(tableCount: 4).rooms, s.rooms);
      expect(s.copyWith(rooms: const []).rooms, isEmpty);
    });
  });
}
