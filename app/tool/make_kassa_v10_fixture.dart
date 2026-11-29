// Erzeugt test/data/fixtures/kassa_v10.sqlite: eine Datenbank im Stand der
// Version 1.13.0 (Datenbank Version 10). Sie geht von `kassa_v9.sqlite` aus
// (Bons, Gutschein, Entwurf, offene Kartenzahlung), lässt sie vom Code von
// 1.13.0 auf Version 10 heben und schreibt die Dinge von Stufe 2 mit dem Code
// von 1.13.0 selbst dazu (`OrderRepository`, `ReceiptRepository`), damit
// Bestellungen, Zeilen, Protokoll und Zettel genau die Form haben, die 1.13.0
// schreibt. Darum läuft es nur, solange `KassaDatabase.schemaVersion` 10 ist
// (sonst bricht es ab); später mit dem Stand von 1.13.0 (Commit b6b4670). Wie
// beim Werkzeug für Version 9 zieht der Code der Bons Flutter mit, darum läuft
// es mit `flutter test`. Aufruf aus `app/`:
//
//   flutter test tool/make_kassa_v10_fixture.dart
//
// Inhalt (alles erfunden, keine echten Namen, keine Schlüssel): alles aus
// `kassa_v9.sqlite`, dazu die Art der Kassa Restaurant mit Küchenbon-Drucker
// am Bondrucker und der Kategorie "getraenke" unter "Kein Zettel", "Tisch 5"
// offen mit zwei Runden (Huhn Bowl für die Küche, Cola ohne; eine Bowl
// storniert, eine Cola bezahlt), "Theke 1" offen nur mit Entwurf, "Theke 2"
// beendet, und je ein Zettel in den Zuständen `failed`, `pending`, `printed`
// und `hidden`.

import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/day_repository.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/receipt_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/catalog.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff.dart';

const _source = 'test/data/fixtures/kassa_v9.sqlite';
const _target = 'test/data/fixtures/kassa_v10.sqlite';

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
  if (version != 10) {
    fail(
      'Abbruch: der Code ist nicht mehr 1.13.0 '
      '(Datenbank-Version $version statt 10).',
    );
  }
  final file = File(_target);
  if (file.existsSync()) file.deleteSync();
  File(_source).copySync(_target);
  final db = KassaDatabase(NativeDatabase(file));
  Future<void> run(String sql) => db.customStatement(sql);

  // Hebt die Datenbank von Version 9 auf Version 10.
  await run('SELECT 1');
  await run(
    "UPDATE settings SET register_kind = 'restaurant', table_count = 12, "
    "kitchen_mode = 'receiptPrinter', "
    "kitchen_skip_categories = '[\"getraenke\"]'",
  );

  // 2026-11-26, ab 12 Uhr: der Tag ist im Fixture offen, also
  // arbeiten wir an ihm weiter.
  final clock = FixedClock(DateTime.utc(2026, 11, 26, 12));
  void later() => clock.value = clock.value.add(const Duration(minutes: 5));
  final days = DayRepository(db, clock);
  final orders = OrderRepository(db, clock, days);
  final receipts = ReceiptRepository(db, clock, days);
  final slips = KitchenSlipRepository(db, clock);
  const skip = {'getraenke'};

  // Tisch 5: Runde 1 (Bowl für die Küche, 2 × Cola ohne), Runde 2 (2 × Bowl).
  later();
  final first = await orders.placeRound(
    orderId: 'bestellung-tisch-5',
    kind: OrderKind.table,
    number: 5,
    roundId: 'tisch-5-runde-1',
    lines: const Cart.empty().add(_bowl).add(_cola).add(_cola),
    staff: _anna,
    kitchenOn: true,
    kitchenSkipCategories: skip,
  );
  later();
  final second = await orders.placeRound(
    orderId: 'bestellung-tisch-5',
    kind: OrderKind.table,
    number: 5,
    roundId: 'tisch-5-runde-2',
    lines: const Cart.empty().add(_bowl).add(_bowl),
    staff: _anna,
    kitchenOn: true,
    kitchenSkipCategories: skip,
  );
  // Ein Stück Bowl aus Runde 2 wird storniert (Zettel "Storno").
  later();
  final bowl2 = second.order.lines.firstWhere(
    (l) => l.round == second.round && l.snapshot.itemId == 'huhn-bowl',
  );
  final cancelled = await orders.cancel(
    'bestellung-tisch-5',
    lineId: bowl2.id,
    quantity: 1,
    reason: CancelReason.wrongEntry,
    staff: _anna,
    kitchenOn: true,
  );
  // Ein Stück Cola wird bezahlt.
  later();
  final cola = cancelled.order.lines.firstWhere(
    (l) => l.snapshot.itemId == 'cola',
  );
  await receipts.finalizeCashSale(
    saleId: 'v10-0001',
    cart: Cart.forOrder(
      CartOrderRef(orderId: 'bestellung-tisch-5', name: cancelled.order.nameDe),
      [(line: cola, quantity: 1)],
    ),
    givenCents: 500,
    staff: _anna,
  );

  // Theke 1: nur ein Entwurf.
  later();
  await orders.saveDraft(
    orderId: 'bestellung-theke-1',
    kind: OrderKind.counter,
    number: 1,
    draft: const Cart.empty().add(_cola),
    staff: _anna,
  );

  // Theke 2: eine Runde, ganz bezahlt, damit zu Ende.
  later();
  final counter = await orders.placeRound(
    orderId: 'bestellung-theke-2',
    kind: OrderKind.counter,
    number: 2,
    roundId: 'theke-2-runde-1',
    lines: const Cart.empty().add(_bowl),
    staff: _anna,
    kitchenOn: true,
    kitchenSkipCategories: skip,
  );
  later();
  await receipts.finalizeCashSale(
    saleId: 'v10-0002',
    cart: Cart.forOrder(
      CartOrderRef(orderId: 'bestellung-theke-2', name: counter.order.nameDe),
      [
        for (final l in counter.order.openLines)
          (line: l, quantity: l.openQuantity),
      ],
    ),
    givenCents: 2000,
    staff: _anna,
  );

  // Vier Zettel: Runde 1 (Tisch 5), Runde 2, Storno und Runde von Theke 2.
  final all = [
    ...await slips.forOrder('bestellung-tisch-5'),
    ...await slips.forOrder('bestellung-theke-2'),
  ];
  if (all.length != 4) fail('Erwartet vier Zettel, gefunden ${all.length}');
  const states = [
    KitchenSlipState.printed,
    KitchenSlipState.failed,
    KitchenSlipState.pending,
    KitchenSlipState.hidden,
  ];
  for (var i = 0; i < 4; i++) {
    await slips.setState(all[i].id, states[i]);
  }
  expect(first.slip, isNotNull);

  await run('VACUUM');
  await db.close();
  // ignore: avoid_print
  print('Geschrieben: $_target (3 Bestellungen, 4 Zettel)');
}
