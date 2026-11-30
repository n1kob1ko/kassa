// Stufe 4b-1, Task 8: eine große Speisekarte (Spec 7): 2000 Artikel, vier
// Sprachen, 60 offene Bestellungen. Der Stand ist so groß, dass seine
// Verschlüsselung im Test spürbar dauert; die Kassa schickt ihn in Teilen
// und gibt dazwischen den Ereignislauf frei. Gemessen wird mit einem
// Zeitgeber, der alle 10 ms feuert: die längste Pause zwischen zwei
// Feuern. Kassa und Handgerät laufen hier im selben Ereignislauf; die
// Leitung im Speicher stellt aber jede Nachricht in einem eigenen Ereignis
// zu (wie zwischen zwei Geräten). Die längste Pause ist deshalb ein
// einzelnes Stück Arbeit: ein Teil verschlüsseln an der Kassa oder einen
// entschlüsseln am Handgerät, nicht beides zusammen.

import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/catalog.dart';
import 'package:kassa/domain/menu_dictionary.dart' show translationLanguages;
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/handheld/handheld_drafts.dart';
import 'package:kassa/remote/command.dart';

import '../support/demo_fixtures.dart' as demo;
import '../support/remote_harness.dart';

/// Der Beispiel-Imbiss und so viele erfundene Artikel, dass es 2000 sind.
Catalog _bigMenu() {
  final base = demo.catalog;
  final categories = [
    ...base.categories,
    for (var k = 0; k < 20; k++)
      Category(
        id: 'gruppe-$k',
        name: 'Gruppe $k',
        position: base.categories.length + k,
      ),
  ];
  final items = [
    ...base.items,
    for (var n = base.items.length; n < 2000; n++)
      Item(
        id: 'artikel-$n',
        name: 'Gericht Nummer $n mit Beilage',
        priceCents: 450 + n % 900,
        categoryId: 'gruppe-${n % 20}',
        taxRate: n.isEven ? TaxRate.reduced1 : TaxRate.normal,
        info:
            'Hausgemacht nach altem Rezept, mit frischen Kräutern und '
            'Gemüse vom Markt, Nummer $n',
        allergens: const {'A', 'C', 'G'},
        position: n,
      ),
  ];
  return Catalog(
    business: base.business,
    categories: categories,
    items: items,
    templates: base.templates,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('2000 Artikel, vier Sprachen, 60 offene Bestellungen: Koppeln, Stand '
      'und eine Runde gehen; der Stand am Handgerät ist gleich; das '
      'Verschicken des Stands hält den Ereignislauf der Kassa nie länger als '
      '200 ms am Stück an', () async {
    final r = await RegisterUnderTest.start();
    addTearDown(r.stop);
    final menu = _bigMenu();
    expect(menu.items, hasLength(2000));
    await r.container.read(catalogRepositoryProvider).importCatalog(menu);
    await r.container.read(translationRepositoryProvider).upsert({
      for (final i in menu.items)
        i.name: {
          for (final l in translationLanguages) l: '${i.name} ($l) – Übersetzt',
        },
    });
    await r.settings.save(
      (await r.settings.current()).copyWith(tableCount: 99),
    );
    for (var t = 1; t <= 60; t++) {
      await r.placeAtRegister(
        orderId: 'gross-$t',
        kind: OrderKind.table,
        number: t,
        roundId: 'gross-$t-1',
        lines: const Cart.empty()
            .add(demo.cola)
            .add(demo.teigtaschen)
            .add(menu.item('artikel-${100 + t}')),
      );
    }
    await r.untilPrinted(limit: const Duration(seconds: 60));
    // Der Publisher liest die Karte einmal aus der Datenbank (an der Kassa
    // beim Start der Zentrale); gemessen wird das Verschicken.
    r.ensureHub();
    final mirror = await r.publisher.current();
    final size = utf8.encode(jsonEncode(mirror.toJson())).length;

    var longest = Duration.zero;
    final beat = Stopwatch()..start();
    final timer = Timer.periodic(const Duration(milliseconds: 10), (_) {
      if (beat.elapsed > longest) longest = beat.elapsed;
      beat.reset();
    });
    final sending = Stopwatch()..start();
    final h = await HandheldUnderTest.pair(
      r,
      pin: annaPin,
      timing: const HarnessTiming(
        silence: Duration(seconds: 5),
        answer: Duration(seconds: 10),
      ),
    );
    sending.stop();
    timer.cancel();
    addTearDown(h.close);
    // ignore: avoid_print
    print(
      'Großer Stand: ${(size / 1024).round()} KiB, Koppeln bis online '
      '${sending.elapsedMilliseconds} ms, längste Sperre des Ereignislaufs '
      '${longest.inMilliseconds} ms',
    );

    expect(h.mirror!.catalog.items, hasLength(2000));
    expect(h.mirror!.orders, hasLength(60));
    expect(size, greaterThan(400 * 1024), reason: 'der Stand ist groß');
    expect(await sameState(r, h), isTrue);
    expect(longest, lessThan(const Duration(milliseconds: 200)));

    // Eine Runde mit einem Artikel aus der großen Karte.
    await h.add(
      'table:61',
      (c) => c.add(h.mirror!.catalog.item('artikel-1999')),
    );
    final placed = await h.drafts.place(
      'table:61',
      const RemotePlace.table(61),
    );
    expect(placed, isA<Placed>(), reason: '$placed');
    await r.untilPrinted();
    await untilSameState(r, [h], limit: const Duration(seconds: 20));
    expect(h.mirror!.orders, hasLength(61));
  }, timeout: const Timeout(Duration(minutes: 3)));
}
