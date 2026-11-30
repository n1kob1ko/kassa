// Erzeugt test/data/fixtures/kassa_v11.sqlite: eine Datenbank im Stand der
// Version 1.14.0 (Datenbank Version 11). Sie geht von `kassa_v10.sqlite` aus
// (Bons, Gutschein, Entwurf, offene Kartenzahlung, Bestellungen und Zettel von
// 1.13.0), lässt sie vom Code von 1.14.0 auf Version 11 heben und schreibt die
// Dinge von Stufe 3a mit dem Code von 1.14.0 selbst dazu
// (`SettingsRepository`, `OrderRepository`, `SoldOutRepository`), damit
// Einstellungen, Zeilen, Gänge, Zettel und Sperren genau die Form haben, die
// 1.14.0 schreibt. Darum läuft es nur, solange `KassaDatabase.schemaVersion`
// 11 ist (sonst bricht es ab); später mit dem Stand von 1.14.0 (Commit
// 901a6e9). Wie beim Werkzeug für Version 10 zieht der Code Flutter mit,
// darum läuft es mit `flutter test`. Aufruf aus `app/`:
//
//   flutter test tool/make_kassa_v11_fixture.dart
//
// Inhalt (alles erfunden, keine echten Namen, keine Schlüssel): alles aus
// `kassa_v10.sqlite`, dazu die Station Bar mit eigenem Drucker, die
// Kategorie "getraenke" bei der Bar, Gänge an, an "Tisch 5" eine dritte Runde
// mit wartendem 2. Gang, "Tisch 7" mit abgerufenem 2. Gang, "Huhn Bowl" heute
// ausverkauft, und je ein Zettel der Bar in den Zuständen `failed` und
// `printed`.

import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/day_repository.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/data/sold_out_repository.dart';
import 'package:kassa/data/station_settings.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/catalog.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff.dart';

const _source = 'test/data/fixtures/kassa_v10.sqlite';
const _target = 'test/data/fixtures/kassa_v11.sqlite';

const _bowl = Item(
  id: 'huhn-bowl',
  name: 'Huhn Bowl',
  priceCents: 1090,
  categoryId: 'bowls',
  taxRate: TaxRate.reduced1,
  position: 0,
);
const _cola = Item(
  id: 'cola',
  name: 'Cola 0,33 l',
  priceCents: 320,
  categoryId: 'getraenke',
  taxRate: TaxRate.normal,
  depositCents: 25,
  favorite: true,
  position: 1,
);

const _anna = Staff(id: 'staff-anna', name: 'Anna', role: StaffRole.staff);

void main() {
  test('schreibt $_target', _write);
}

Future<void> _write() async {
  // Erst die Version prüfen, dann die eingecheckte Datei löschen: mit dem
  // Code einer späteren Version bleibt sie, wie sie ist.
  final probe = KassaDatabase(NativeDatabase.memory());
  final version = probe.schemaVersion;
  await probe.close();
  if (version != 11) {
    fail(
      'Abbruch: der Code ist nicht mehr 1.14.0 '
      '(Datenbank-Version $version statt 11).',
    );
  }
  final file = File(_target);
  if (file.existsSync()) file.deleteSync();
  File(_source).copySync(_target);
  final db = KassaDatabase(NativeDatabase(file));

  // Hebt die Datenbank von Version 10 auf Version 11.
  await db.customStatement('SELECT 1');

  // Die Bar mit eigenem Drucker, die Getränke bei der Bar, Gänge an.
  final settings = SettingsRepository(db);
  final before = await settings.current();
  await settings.save(
    before.copyWith(
      stations: const [
        Station(
          key: 'bar',
          ownPrinter: true,
          printerKind: PrinterKind.network,
          printerAddress: '192.168.1.70:9100',
          printerName: 'Bar',
        ),
      ],
      categoryStations: const {'getraenke': 'bar'},
      coursesEnabled: true,
    ),
  );

  // 2026-11-26, ab 13 Uhr: der Tag ist im Fixture offen, also arbeiten wir
  // an ihm weiter.
  final clock = FixedClock(DateTime.utc(2026, 11, 26, 13));
  void later() => clock.value = clock.value.add(const Duration(minutes: 5));
  final days = DayRepository(db, clock);
  final orders = OrderRepository(db, clock, days);
  final slips = KitchenSlipRepository(db, clock);
  final soldOut = SoldOutRepository(db, clock);
  const skip = {'getraenke'};

  // Tisch 5, Runde 3: Cola sofort (Bar), Huhn Bowl im 2. Gang (wartet).
  later();
  final third = await orders.placeRound(
    orderId: 'bestellung-tisch-5',
    kind: OrderKind.table,
    number: 5,
    roundId: 'tisch-5-runde-3',
    lines: const Cart.empty().add(_cola).nextCourse(1).add(_bowl),
    staff: _anna,
    kitchenOn: true,
    kitchenSkipCategories: skip,
  );
  if (third.order.nextWaitingCourse != 2) {
    fail('Tisch 5: der 2. Gang wartet nicht');
  }

  // Tisch 7: Cola und Huhn Bowl sofort, Huhn Bowl im 2. Gang, der dann
  // abgerufen wird.
  later();
  await orders.placeRound(
    orderId: 'bestellung-tisch-7',
    kind: OrderKind.table,
    number: 7,
    roundId: 'tisch-7-runde-1',
    lines: const Cart.empty().add(_cola).add(_bowl).nextCourse(1).add(_bowl),
    staff: _anna,
    kitchenOn: true,
    kitchenSkipCategories: skip,
  );
  later();
  final called = await orders.callCourse(
    'bestellung-tisch-7',
    staff: _anna,
    kitchenOn: true,
  );
  if (called.course != 2) fail('Tisch 7: abgerufen ist ${called.course}');

  // Huhn Bowl heute ausverkauft.
  later();
  await soldOut.mark('huhn-bowl', staff: _anna);

  // Die Zettel der Bar: Tisch 5 scheitert, Tisch 7 ist gedruckt. Die neuen
  // Zettel der Küche bleiben, wie sie sind.
  final bar = [
    for (final s in [
      ...await slips.forOrder('bestellung-tisch-5'),
      ...await slips.forOrder('bestellung-tisch-7'),
    ])
      if (s.station == 'bar') s,
  ];
  if (bar.length != 2) fail('Erwartet zwei Zettel der Bar, ${bar.length}');
  await slips.setState(
    bar.singleWhere((s) => s.orderId == 'bestellung-tisch-5').id,
    KitchenSlipState.failed,
  );
  await slips.setState(
    bar.singleWhere((s) => s.orderId == 'bestellung-tisch-7').id,
    KitchenSlipState.printed,
  );

  await db.customStatement('VACUUM');
  await db.close();
  // ignore: avoid_print
  print('Geschrieben: $_target (4 Bestellungen, 2 Zettel der Bar)');
}
