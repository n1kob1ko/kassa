// Erzeugt test/data/fixtures/kassa_v13.sqlite: eine Datenbank im Stand der
// Version 1.16.0 (Datenbank Version 13). Wie `make_kassa_v12_fixture.dart`
// geht es von einer leeren Datenbank aus und schreibt alles mit dem Code von
// 1.16.0 selbst (`CatalogRepository`, `StaffRepository`,
// `SettingsRepository`, `OrderRepository`, `ReceiptRepository`), damit
// Einstellungen, Bestellungen, Zeilen, Protokoll, Zettel und Bons genau die
// Form haben, die 1.16.0 schreibt. Darum läuft es nur, solange
// `KassaDatabase.schemaVersion` 13 ist (sonst bricht es ab); später mit dem
// Stand von 1.16.0 (Commit 8182fee). Der Code der Bons zieht Flutter mit,
// darum läuft es mit `flutter test`. Aufruf aus `app/`:
//
//   flutter test tool/make_kassa_v13_fixture.dart
//
// Inhalt (alles erfunden, keine echten Namen, keine Schlüssel): die
// Speisekarte des Beispiel-Imbiss, Chef und Anna, Restaurant mit zwei Räumen
// ("lokal" Tisch 1 bis 12, "gastgarten" Tisch 20 bis 27) mit Plan, die
// Station Bar (Getränke), Gänge an, die drei Einstellungen von Stufe 4a
// gesetzt (nur eigene Tische, nach dem Bonieren abmelden, Trinkgeld bar);
// drei offene Bestellungen: Tisch 3 von Anna mit einer Runde, Tisch 21 vom
// Chef mit zwei Gängen (der 2. wartet), danach an Anna übergeben, Theke 1
// von Anna nur mit Entwurf; zwei geschlossene: Tisch 5 von Anna und Theke 2
// vom Chef, beide bar bezahlt, am selben Tag.

import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart' show KitchenMode, RegisterKind;
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/catalog_repository.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/day_repository.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/receipt_repository.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/data/staff_repository.dart';
import 'package:kassa/data/station_settings.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/room.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/domain/table_access.dart';

import '../test/support/demo_fixtures.dart';

const _target = 'test/data/fixtures/kassa_v13.sqlite';

void main() {
  test('schreibt $_target', _write);
}

Future<void> _write() async {
  // Erst die Version prüfen, dann die eingecheckte Datei löschen: mit dem
  // Code einer späteren Version bleibt sie, wie sie ist.
  final probe = KassaDatabase(NativeDatabase.memory());
  final version = probe.schemaVersion;
  await probe.close();
  if (version != 13) {
    fail(
      'Abbruch: der Code ist nicht mehr 1.16.0 '
      '(Datenbank-Version $version statt 13).',
    );
  }
  final file = File(_target);
  if (file.existsSync()) file.deleteSync();
  final db = KassaDatabase(NativeDatabase(file));

  // Legt die Tabellen von Version 13 an.
  await db.customStatement('SELECT 1');

  await CatalogRepository(db).importCatalog(catalog);
  final staffRepo = StaffRepository(db);
  final chef = await staffRepo.create(
    name: 'Chef',
    pin: '4711',
    role: StaffRole.chef,
  );
  final anna = await staffRepo.create(
    name: 'Anna',
    pin: '1234',
    role: StaffRole.staff,
  );

  // Restaurant mit zwei Räumen und Plan, die Bar mit eigenem Drucker für
  // die Getränke, Gänge an, Küchenbon am Bondrucker, die Schalter von 4a.
  final settings = SettingsRepository(db);
  await settings.save(
    (await settings.current()).copyWith(
      registerKind: RegisterKind.restaurant,
      tableCount: 12,
      kitchenMode: KitchenMode.receiptPrinter,
      stations: const [
        Station(
          key: 'bar',
          ownPrinter: true,
          printerKind: PrinterKind.network,
          printerAddress: '192.0.2.70:9100',
          printerName: 'Bar',
        ),
      ],
      categoryStations: const {'getraenke': 'bar'},
      coursesEnabled: true,
      rooms: const [
        Room(
          key: 'lokal',
          first: 1,
          count: 12,
          plan: {
            3: TablePlace(x: 2, y: 1),
            5: TablePlace(x: 4, y: 1, shape: TableShape.wide),
          },
        ),
        Room(
          key: 'gastgarten',
          first: 20,
          count: 8,
          plan: {21: TablePlace(x: 1, y: 0, shape: TableShape.round)},
        ),
      ],
      tableAccess: TableAccess.own,
      logoutAfterOrder: true,
      tipPayoutCash: true,
    ),
  );

  // Allergene an zwei Artikeln.
  final catalogRepo = CatalogRepository(db);
  await catalogRepo.setItemAllergens('huhn-bowl', {'A', 'F'});
  await catalogRepo.setItemAllergens('teigtaschen', {'A', 'C', 'G'});

  // 2026-11-29, ab 17 Uhr.
  final clock = FixedClock(DateTime.utc(2026, 11, 29, 17));
  void later() => clock.value = clock.value.add(const Duration(minutes: 5));
  final days = DayRepository(db, clock);
  final orders = OrderRepository(db, clock, days);
  final receipts = ReceiptRepository(db, clock, days);
  const skip = <String>{};

  // Tisch 3, Anna: eine Runde.
  later();
  await orders.placeRound(
    orderId: 'bestellung-tisch-3',
    kind: OrderKind.table,
    number: 3,
    roundId: 'tisch-3-runde-1',
    lines: const Cart.empty().add(cola).add(cola).add(teigtaschen),
    staff: anna,
    kitchenOn: true,
    kitchenSkipCategories: skip,
  );

  // Tisch 21, Chef: Cola und Teigtaschen sofort, Huhn Bowl im 2. Gang (wartet).
  later();
  final t21 = await orders.placeRound(
    orderId: 'bestellung-tisch-21',
    kind: OrderKind.table,
    number: 21,
    roundId: 'tisch-21-runde-1',
    lines: const Cart.empty()
        .add(cola)
        .add(teigtaschen)
        .nextCourse(1)
        .add(huhnBowl, options: [xxl, nudeln]),
    staff: chef,
    kitchenOn: true,
    kitchenSkipCategories: skip,
  );
  if (t21.order.nextWaitingCourse != 2) {
    fail('Tisch 21: der 2. Gang wartet nicht');
  }

  // Tisch 21: der Chef übergibt an Anna.
  later();
  await orders.handOver('bestellung-tisch-21', to: anna, by: chef);

  // Theke 1, Anna: nur ein Entwurf.
  later();
  await orders.saveDraft(
    orderId: 'bestellung-theke-1',
    kind: OrderKind.counter,
    number: 1,
    draft: const Cart.empty().add(cola),
    staff: anna,
  );

  // Tisch 5, Anna: eine Runde, ganz bar bezahlt, damit zu Ende.
  later();
  final t5 = await orders.placeRound(
    orderId: 'bestellung-tisch-5',
    kind: OrderKind.table,
    number: 5,
    roundId: 'tisch-5-runde-1',
    lines: const Cart.empty().add(cola).add(teigtaschen),
    staff: anna,
    kitchenOn: true,
    kitchenSkipCategories: skip,
  );
  later();
  await receipts.finalizeCashSale(
    saleId: 'v13-0001',
    cart: _billAll(t5.order),
    givenCents: 2000,
    staff: anna,
  );

  // Theke 2, Chef: eine Runde, ganz bar bezahlt.
  later();
  final theke2 = await orders.placeRound(
    orderId: 'bestellung-theke-2',
    kind: OrderKind.counter,
    number: 2,
    roundId: 'theke-2-runde-1',
    lines: const Cart.empty().add(huhnBowl, options: [normal, reis]),
    staff: chef,
    kitchenOn: true,
    kitchenSkipCategories: skip,
  );
  later();
  await receipts.finalizeCashSale(
    saleId: 'v13-0002',
    cart: _billAll(theke2.order),
    givenCents: 2000,
    staff: chef,
  );

  final states = {
    for (final r in await db
        .customSelect('SELECT id, state, owner_name FROM orders ORDER BY id')
        .get())
      r.read<String>('id'): (
        r.read<String>('state'),
        r.read<String?>('owner_name'),
      ),
  };
  if (states.values.where((s) => s.$1 == 'open').length != 3 ||
      states.values.where((s) => s.$1 == 'closed').length != 2) {
    fail('Erwartet drei offene und zwei geschlossene Bestellungen: $states');
  }
  if (states['bestellung-tisch-21']?.$2 != 'Anna') {
    fail('Tisch 21 ist nicht an Anna übergeben: $states');
  }

  await db.customStatement('VACUUM');
  await db.close();
  // ignore: avoid_print
  print('Geschrieben: $_target ($states)');
}

/// Alles Offene von [order] auf einen Bon.
Cart _billAll(Order order) =>
    Cart.forOrder(CartOrderRef(orderId: order.id, name: order.nameDe), [
      for (final l in order.openLines) (line: l, quantity: l.openQuantity),
    ]);
