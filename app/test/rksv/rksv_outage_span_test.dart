// Der Sammelbeleg nennt Beginn und Ende des Ausfalls (Erlass des BMF vom
// 2.1.2026, Abschnitt 3.6.1: "Aus dem Beleg muss der Beginn und das Ende des
// Ausfalles … hervorgehen (zB durch Angabe der jeweiligen laufenden
// Nummer)").

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/domain/receipt.dart';

import '../support/fake_signature_unit.dart';
import '../support/rksv_rig.dart';
import '../support/sales.dart' show cart;

void main() {
  late RksvRig rig;

  setUp(() async {
    rig = await RksvRig.open();
    rig.clock.value = DateTime(2026, 12, 10, 12);
    await rig.service.enableProbe(staff: rig.chef);
  });
  tearDown(() => rig.close());

  Future<Receipt> collectiveAfter(Receipt sale) async {
    final all = [
      for (final e in await rig.entries(1))
        await rig.receipts.byId(e.receiptId),
    ];
    return all.lastWhere(
      (r) => r.kind == ReceiptKind.collective && r.number < sale.number,
    );
  }

  test('Sammelbeleg nennt ersten und letzten Bon des Ausfalls mit Zeit und '
      'Anzahl', () async {
    await rig.sell('vorher', cart);
    rig.fake.mode = FakeMode.error;
    rig.clock.value = DateTime(2026, 12, 10, 12, 3, 7);
    final first = await rig.sell('a1', cart);
    rig.clock.value = DateTime(2026, 12, 10, 12, 4);
    await rig.sell('a2', cart);
    rig.clock.value = DateTime(2026, 12, 10, 12, 5, 30);
    final last = await rig.sell('a3', cart);
    rig.fake.mode = FakeMode.ok;
    rig.clock.value = DateTime(2026, 12, 10, 12, 9);
    final after = await rig.sell('danach', cart);

    final collective = await collectiveAfter(after);
    final span = collective.rksv!.outage!;
    expect(span.firstNumber, first.number);
    expect(span.firstAt, DateTime(2026, 12, 10, 12, 3, 7));
    expect(span.lastNumber, last.number);
    expect(span.lastAt, DateTime(2026, 12, 10, 12, 5, 30));
    expect(span.count, 3);
  });

  test('zweiter Ausfall: nur seine eigenen Bons', () async {
    rig.fake.mode = FakeMode.error;
    await rig.sell('a1', cart);
    rig.fake.mode = FakeMode.ok;
    await rig.sell('dazwischen', cart);
    rig.fake.mode = FakeMode.error;
    final second = await rig.sell('b1', cart);
    rig.fake.mode = FakeMode.ok;
    final after = await rig.sell('danach', cart);

    final span = (await collectiveAfter(after)).rksv!.outage!;
    expect((span.firstNumber, span.lastNumber, span.count), (
      second.number,
      second.number,
      1,
    ));
  });

  test('andere Bons haben keine Angabe zum Ausfall', () async {
    final sale = await rig.sell('s', cart);
    expect(sale.rksv!.outage, isNull);
    rig.fake.mode = FakeMode.error;
    final damaged = await rig.sell('a', cart);
    expect(damaged.rksv!.outage, isNull);
  });
}
