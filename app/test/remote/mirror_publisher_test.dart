// Stufe 4b-1, Task 5: die Kassa liest den Stand für die Handgeräte aus der
// Datenbank und meldet jede Änderung (Spec 5.1, 5.5 "Eine Wahrheit",
// "Speisekarte ändert sich").

import 'dart:convert';

import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/translation_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/catalog.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/domain/table_access.dart';
import 'package:kassa/remote/mirror.dart';
import 'package:kassa/remote/mirror_publisher.dart';
import 'package:kassa/remote/mirror_wire.dart';

import '../support/demo_fixtures.dart';
import '../support/orders.dart';
import 'runner_rig.dart';

/// Die Abschnitte von [m] ohne Nummer und Zeit.
Map<String, dynamic> _content(RegisterMirror m) =>
    m.toJson()..remove('seq')..remove('at');

/// So lange, dass jede Änderung gemeldet ist ([MirrorPublisher.settle] ist
/// 50 ms).
const _quiet = Duration(milliseconds: 300);

void main() {
  late RunnerRig rig;
  late MirrorPublisher publisher;
  late ValueNotifier<Set<String>> printing;
  final opened = <MirrorPublisher>[];

  MirrorPublisher open() {
    final p = MirrorPublisher(
      catalog: rig.shop.catalogRepo,
      translations: TranslationRepository(rig.shop.db),
      staff: rig.shop.staffRepo,
      settings: rig.settings,
      soldOut: rig.soldOut,
      orders: rig.orders,
      slips: rig.slips,
      clock: rig.shop.clock,
      printing: printing,
    );
    opened.add(p);
    return p;
  }

  /// Der Stand, wie ein neuer Publisher ihn jetzt aus der Datenbank liest.
  Future<Map<String, dynamic>> fresh() async {
    final p = open();
    final m = await p.current();
    await p.close();
    return _content(m);
  }

  setUp(() async {
    rig = await RunnerRig.open();
    printing = ValueNotifier(const {});
    publisher = open();
  });
  tearDown(() async {
    for (final p in opened) {
      await p.close();
    }
    opened.clear();
    await rig.close();
    printing.dispose();
  });

  /// Wie der Drucker der Kassa: jeder wartende Zettel druckt (er steht kurz
  /// in [printing]) und ist danach gedruckt.
  Future<void> printPending() async {
    for (final s in await rig.slips.watchAllMissing().first) {
      if (s.state != KitchenSlipState.pending) continue;
      printing.value = {...printing.value, s.id};
      await rig.slips.setState(s.id, KitchenSlipState.printed);
      printing.value = {...printing.value}..remove(s.id);
    }
  }

  test('der erste Stand: Speisekarte, Personen ohne PIN, Einstellungen, nur '
      'offene Bestellungen, eine Bestellung nur mit Entwurf ohne Zeilen', () async {
    await tisch5(rig.orders);
    final closed = await tableOrder(rig.orders, number: 6);
    await rig.orders.cancelAllOpen(
      closed.id,
      reason: CancelReason.wrongEntry,
      staff: rig.anna,
      kitchenOn: false,
    );
    await rig.orders.saveDraft(
      orderId: 'entwurf-3',
      kind: OrderKind.table,
      number: 3,
      draft: const Cart.empty().add(cola),
      staff: rig.ben,
    );
    rig.shop.clock.value = DateTime(2026, 11, 17, 12, 30, 15, 250);

    final m = await publisher.current();
    expect(m.at, DateTime(2026, 11, 17, 12, 30, 15, 250).toUtc());
    expect(m.at.isUtc, isTrue);
    expect(m.catalog.items, isNotEmpty);
    expect(m.menuStamp, matches(RegExp(r'^[0-9a-f]{16}$')));
    expect({for (final s in m.staff) s.name}, {'Anna', 'Chef', 'Ben'});
    expect(m.config.tableAccess, TableAccess.all);
    expect(m.config.orderCancelChefOnly, isFalse);
    expect({for (final o in m.orders) o.id}, {tisch5Id, 'entwurf-3'});
    final draftOnly = m.orders.firstWhere((o) => o.id == 'entwurf-3');
    expect(draftOnly.lines, isEmpty);
    expect(draftOnly.draft.isEmpty, isTrue);
    expect(draftOnly.ownerName, 'Ben');

    final text = jsonEncode(m.toJson());
    expect(text, isNot(contains('"pin')));
    expect(text, isNot(contains('draft')));
    for (final r in await rig.shop.db.select(rig.shop.db.staffRows).get()) {
      expect(text, isNot(contains(r.pinHash)));
      expect(text, isNot(contains(r.pinSalt)));
    }
    // Der Stand von jetzt bleibt der gehaltene.
    expect(identical(await publisher.current(), await publisher.current()),
        isTrue);
  });

  test('MirrorPublisher: Runde, Storno, Gang, Wechsel, Übergabe, Ende einer '
      'Bestellung, "ausverkauft", Einstellung "Nur wer zuständig ist", neue '
      'Person, geänderter Preis, gescheiterter Küchenbon: je eine Änderung '
      'mit genau dem betroffenen Abschnitt', () async {
    final order = await tisch5(rig.orders);
    await printPending();
    var seq = (await publisher.current()).seq;
    await Future<void>.delayed(_quiet);
    final got = <MirrorChange>[];
    final sub = publisher.changes.listen(got.add);
    addTearDown(sub.cancel);

    Future<MirrorChange> step(
      String what,
      Future<void> Function() action,
      Set<String> sections,
    ) async {
      final before = got.length;
      await action();
      await printPending();
      await Future<void>.delayed(_quiet);
      expect(got.length, before + 1, reason: what);
      final c = got.last;
      expect(c.seq, ++seq, reason: what);
      expect(c.toJson().keys.toSet(), {'seq', 'at', ...sections}, reason: what);
      return c;
    }

    var c = await step(
      'Runde',
      () => rig.orders.placeRound(
        orderId: tisch5Id,
        kind: OrderKind.table,
        number: 5,
        roundId: 'runde-3',
        lines: const Cart.empty().add(cola).nextCourse(1).add(teigtaschen),
        staff: rig.ben,
        kitchenOn: true,
        kitchenSkipCategories: const {},
      ),
      {'put'},
    );
    expect(c.ordersPut!.single.rounds.length, 3);
    expect(c.ordersPut!.single.waitingCourses, [2]);

    c = await step(
      'Storno',
      () => rig.orders.cancel(
        tisch5Id,
        lineId: lineOfItem(order, 'cola').id,
        quantity: 1,
        reason: CancelReason.complaint,
        staff: rig.chef,
        kitchenOn: true,
      ),
      {'put'},
    );
    expect(c.ordersPut!.single.cancelReasons.values.single, [
      CancelReason.complaint,
    ]);

    c = await step(
      'Gang',
      () => rig.orders.callCourse(tisch5Id, staff: rig.ben, kitchenOn: true),
      {'put'},
    );
    expect(c.ordersPut!.single.courseCalled, 2);

    c = await step(
      'Wechsel',
      () => rig.orders.moveToTable(
        tisch5Id,
        8,
        staff: rig.ben,
        kitchenOn: true,
      ),
      {'put'},
    );
    expect(c.ordersPut!.single.number, 8);

    c = await step(
      'Übergabe',
      () => rig.orders.handOver(tisch5Id, to: rig.chef, by: rig.anna),
      {'put'},
    );
    expect(c.ordersPut!.single.ownerName, 'Chef');

    c = await step(
      'Entwurf an der Kassa',
      () => rig.orders.saveDraft(
        orderId: 'entwurf-2',
        kind: OrderKind.table,
        number: 2,
        draft: const Cart.empty().add(cola),
        staff: rig.anna,
      ),
      {'put'},
    );
    expect(c.ordersPut!.single.lines, isEmpty);

    // Was das Handgerät nicht sieht, meldet nichts: der Entwurf wächst, der
    // Bon von heute an der Kassa ändert sich.
    final quiet = got.length;
    await rig.orders.saveDraft(
      orderId: 'entwurf-2',
      kind: OrderKind.table,
      number: 2,
      draft: const Cart.empty().add(cola).add(teigtaschen),
      staff: rig.anna,
    );
    await rig.settings.writeDraft('{"lines":[]}');
    await Future<void>.delayed(_quiet);
    expect(got.length, quiet);

    c = await step(
      'Ende einer Bestellung',
      () => rig.orders.cancelAllOpen(
        tisch5Id,
        reason: CancelReason.guestDeclined,
        staff: rig.chef,
        kitchenOn: true,
      ),
      {'drop'},
    );
    expect(c.ordersDrop, [tisch5Id]);

    c = await step(
      'ausverkauft',
      () => rig.soldOut.mark('cola', staff: rig.anna),
      {'soldOut'},
    );
    expect(c.soldOut, {'cola'});

    c = await step(
      'Nur wer zuständig ist',
      () => rig.configure((s) => s.copyWith(tableAccess: TableAccess.own)),
      {'config'},
    );
    expect(c.config!.tableAccess, TableAccess.own);

    c = await step(
      'neue Person',
      () => rig.shop.staffRepo.create(
        name: 'Dora',
        pin: '4444',
        role: StaffRole.staff,
      ),
      {'staff'},
    );
    expect([for (final s in c.staff!) s.name], contains('Dora'));
    expect(jsonEncode(c.toJson()), isNot(contains('4444')));

    final stamp = (await publisher.current()).menuStamp;
    c = await step(
      'geänderter Preis',
      () => rig.shop.catalogRepo.updateItem('cola', priceCents: 390),
      {'menu'},
    );
    expect(c.catalog!.item('cola').priceCents, 390);
    expect(c.menuStamp, isNot(stamp));
    expect((await publisher.current()).menuStamp, c.menuStamp);

    // Ein Küchenbon, der gerade druckt, fehlt nicht; scheitert er, fehlt er.
    final other = await tableOrder(rig.orders, number: 11);
    final slip = (await rig.slips.forOrder(other.id)).first;
    printing.value = {slip.id};
    await Future<void>.delayed(_quiet);
    seq = got.last.seq;
    expect(got.last.toJson().keys.toSet(), {'seq', 'at', 'put'});
    c = await step(
      'gescheiterter Küchenbon',
      () async {
        await rig.slips.setState(slip.id, KitchenSlipState.failed);
        printing.value = const {};
      },
      {'slips'},
    );
    expect(c.missingSlips!.single.slipId, slip.id);
    expect(c.missingSlips!.single.orderId, other.id);
    expect(c.missingSlips!.single.station, 'kitchen');

    // Am Ende ist der gehaltene Stand der der Datenbank.
    expect(_content(await publisher.current()), await fresh());
  });

  test('zehn Änderungen in 20 ms sind eine Änderung; current und alle '
      'changes der Reihe nach ergeben den Stand der Datenbank', () async {
    await tisch5(rig.orders);
    final start = await publisher.current();
    await Future<void>.delayed(_quiet);
    final got = <MirrorChange>[];
    final sub = publisher.changes.listen(got.add);
    addTearDown(sub.cancel);

    final ids = [for (final i in catalog.items) i.id];
    // Zehn Schreibvorgänge auf einmal, ohne Pause dazwischen.
    Future<void> burst(int n) => Future.wait([
        for (var k = 0; k < 8; k++)
          rig.soldOut.mark(ids[(n * 8 + k) % ids.length], staff: rig.anna),
        rig.orders.handOver(
          tisch5Id,
          to: n.isEven ? rig.chef : rig.ben,
          by: rig.anna,
        ),
        rig.configure((s) => s.copyWith(tableCount: 20 + n)),
      ]);

    await burst(0);
    await Future<void>.delayed(_quiet);
    expect(got.length, 1);
    expect(got.single.seq, start.seq + 1);
    expect(got.single.toJson().keys.toSet(), {
      'seq',
      'at',
      'soldOut',
      'put',
      'config',
    });

    await burst(1);
    await Future<void>.delayed(_quiet);
    await burst(2);
    await Future<void>.delayed(_quiet);
    expect(got.length, 3);

    var applied = start;
    for (final c in got) {
      applied = applied.apply(
        MirrorChange.fromJson(
          jsonDecode(jsonEncode(c.toJson())) as Map<String, dynamic>,
        ),
      );
    }
    expect(applied, await publisher.current());
    expect(_content(applied), await fresh());
  });

  test('wer spät zuhört, bekommt nichts Gesammeltes; nach close kommt '
      'nichts mehr', () async {
    await publisher.current();
    await rig.soldOut.mark('cola', staff: rig.anna);
    await Future<void>.delayed(_quiet);
    final late = await publisher.current();
    expect(late.soldOut, {'cola'});
    final got = <MirrorChange>[];
    final sub = publisher.changes.listen(got.add);
    addTearDown(sub.cancel);
    await Future<void>.delayed(_quiet);
    expect(got, isEmpty);

    await rig.soldOut.mark('teigtaschen', staff: rig.anna);
    await Future<void>.delayed(_quiet);
    expect(got.single.seq, late.seq + 1);

    var done = false;
    publisher.changes.listen((_) {}, onDone: () => done = true);
    await publisher.close();
    await rig.soldOut.clear('cola');
    await Future<void>.delayed(_quiet);
    expect(got.length, 1);
    expect(done, isTrue);
  });

  test('Küchenbon fehlt wie an der Kassa: wartend und nicht im Druck fehlt, '
      'wartend im Druck fehlt nicht; endet der Druck ohne Erfolg, kommt eine '
      'Änderung mit missingSlips', () async {
    final o = await tableOrder(rig.orders, number: 4);
    final slip = (await rig.slips.forOrder(o.id)).single;
    expect(slip.state, KitchenSlipState.pending);

    // Nach einem Neustart druckt nichts: der Zettel fehlt, wie an der Kassa.
    final m = await publisher.current();
    expect(m.missingSlips, [MissingSlip(slipId: slip.id, orderId: o.id)]);
    await Future<void>.delayed(_quiet);
    final got = <MirrorChange>[];
    final sub = publisher.changes.listen(got.add);
    addTearDown(sub.cancel);

    // Er druckt gerade: er fehlt nicht.
    printing.value = {slip.id};
    await Future<void>.delayed(_quiet);
    expect(got.single.toJson().keys.toSet(), {'seq', 'at', 'slips'});
    expect(got.single.missingSlips, isEmpty);
    final other = open();
    expect((await other.current()).missingSlips, isEmpty);

    // Der Druck endet ohne Erfolg: der Zettel wartet weiter und fehlt.
    printing.value = const {};
    await Future<void>.delayed(_quiet);
    expect(got.length, 2);
    expect(got.last.toJson().keys.toSet(), {'seq', 'at', 'slips'});
    expect(got.last.missingSlips, [
      MissingSlip(slipId: slip.id, orderId: o.id),
    ]);
  });

  test('open: eine Änderung zwischen open und listen kommt an; zwei open zu '
      'verschiedenen Zeiten bekommen je ihre lückenlose Folge; nach dem '
      'Abbestellen hält der Publisher nichts mehr; close beendet die Ströme', () async {
    final a = await publisher.open();
    // Fällt genau zwischen die Rückgabe von open und das listen.
    await rig.soldOut.mark('cola', staff: rig.anna);
    await Future<void>.delayed(_quiet);
    final gotA = <MirrorChange>[];
    var doneA = false;
    final subA = a.changes.listen(gotA.add, onDone: () => doneA = true);
    await Future<void>.delayed(Duration.zero);
    expect([for (final c in gotA) c.seq], [a.mirror.seq + 1]);
    expect(gotA.single.soldOut, {'cola'});

    final b = await publisher.open();
    expect(b.mirror.seq, a.mirror.seq + 1);
    expect(b.mirror.soldOut, {'cola'});
    await rig.soldOut.mark('teigtaschen', staff: rig.anna);
    await Future<void>.delayed(_quiet);
    final gotB = <MirrorChange>[];
    final subB = b.changes.listen(gotB.add);
    await Future<void>.delayed(Duration.zero);
    expect([for (final c in gotA) c.seq], [a.mirror.seq + 1, a.mirror.seq + 2]);
    expect([for (final c in gotB) c.seq], [b.mirror.seq + 1]);

    // Beide ergeben den Stand der Datenbank.
    var fromA = a.mirror;
    for (final c in gotA) {
      fromA = fromA.apply(c);
    }
    var fromB = b.mirror;
    for (final c in gotB) {
      fromB = fromB.apply(c);
    }
    expect(_content(fromA), await fresh());
    expect(fromB, fromA);

    // Abbestellt: der Publisher hält für B nichts mehr.
    expect(publisher.openFeeds, 2);
    await subB.cancel();
    expect(publisher.openFeeds, 1);
    await rig.soldOut.clear('cola');
    await Future<void>.delayed(_quiet);
    expect(gotA.length, 3);
    expect(gotB.length, 1);

    await publisher.close();
    await Future<void>.delayed(Duration.zero);
    expect(doneA, isTrue);
    expect(publisher.openFeeds, 0);
    await subA.cancel();
  });

  test('der Stempel: die Kassa liest die Karte wie der CommandRunner, das '
      'Handgerät liest den Stand aus dem JSON, auch mit anderer Reihenfolge '
      'der Schlüssel; beide sind gleich', () async {
    await rig.shop.catalogRepo.importCatalog(edgeCatalog());
    // Ein Artikel außer Verkauf zwischen anderen; nur er nutzt "unbenutzt".
    await rig.shop.catalogRepo.updateItem('b1', inSale: false);
    // Ein Artikel im Verkauf in einer stillgelegten Kategorie.
    await rig.shop.db.customStatement(
      "UPDATE categories SET archived = 1 WHERE id = 'kat-c'",
    );
    final db = (await rig.shop.catalogRepo.current())!;
    expect(db.categories.map((k) => k.id), isNot(contains('kat-c')));
    expect(db.item('c1').categoryId, 'kat-c');

    final m = await publisher.current();
    expect(m.catalog.items.map((i) => i.id), ['a1', 'c1', 'a2']);
    await expectSameStamp(rig, m);
  });

  test('2000 Artikel mit Extras und vier Sprachen, 60 offene Bestellungen: '
      'das JSON des Stands ist kleiner als 3 MiB', () async {
    final big = bigCatalog();
    await rig.shop.catalogRepo.importCatalog(big);
    await TranslationRepository(rig.shop.db).upsert(bigTranslations(big));
    final staff = [rig.anna, rig.ben, rig.chef];
    for (var n = 1; n <= 60; n++) {
      Cart lines(int round) {
        var cart = const Cart.empty();
        for (var k = 0; k < 4; k++) {
          final item = big.items[(n * 37 + round * 11 + k * 5) % 2000];
          final t = big.templateOf(item);
          cart = cart.add(
            item,
            options: [
              if (t != null)
                for (final g in t.groups) g.options[(n + k) % g.options.length],
            ],
          );
        }
        return cart;
      }

      for (var round = 1; round <= 2; round++) {
        await rig.orders.placeRound(
          orderId: 'bestellung-$n',
          kind: n <= 50 ? OrderKind.table : OrderKind.counter,
          number: n <= 50 ? n : n - 50,
          roundId: 'bestellung-$n-runde-$round',
          lines: lines(round),
          staff: staff[n % 3],
          kitchenOn: true,
          kitchenSkipCategories: const {},
        );
      }
    }

    await printPending();
    final m = await publisher.current();
    expect(m.catalog.items.length, 2000);
    // Der Stempel, den die Kassa prüft, ist der, den das Handgerät liest.
    await expectSameStamp(rig, m);
    expect(m.orders.length, 60);
    expect(m.dictionary.entries.length, greaterThan(2000));
    final bytes = utf8.encode(jsonEncode(m.toJson())).length;
    expect(bytes, lessThan(3 * 1024 * 1024));
    // Gemessen mit dieser Form: 704 414 Bytes (Wörterbuch 375 KB, Karte
    // 190 KB, Bestellungen 138 KB). Die Grenze hier fängt ein Zurückfallen
    // auf eine breitere Form.
    expect(bytes, lessThan(800 * 1024));

    // Eine typische Änderung: eine Runde mit drei Zeilen.
    await Future<void>.delayed(_quiet);
    final got = <MirrorChange>[];
    final sub = publisher.changes.listen(got.add);
    addTearDown(sub.cancel);
    var cart = const Cart.empty();
    for (final i in [3, 400, 1999]) {
      final item = big.items[i];
      final t = big.templateOf(item);
      cart = cart.add(
        item,
        options: [
          if (t != null)
            for (final g in t.groups) g.options.first,
        ],
      );
    }
    await rig.orders.placeRound(
      orderId: 'bestellung-61',
      kind: OrderKind.table,
      number: 61,
      roundId: 'bestellung-61-runde-1',
      lines: cart,
      staff: rig.anna,
      kitchenOn: true,
      kitchenSkipCategories: const {},
    );
    await printPending();
    await Future<void>.delayed(_quiet);
    final change = utf8.encode(jsonEncode(got.single.toJson())).length;
    // Gemessen: 866 Bytes (die ganze Bestellung mit ihren drei Zeilen).
    expect(change, lessThan(1024));
  });
}

/// 2000 Artikel in 40 Kategorien; jeder zweite mit einer von 40 Vorlagen
/// (je drei Gruppen mit fünf Optionen); Namen, Hinweise und Allergene wie
/// in einer echten Karte.
Catalog bigCatalog() {
  const letters = ['A', 'C', 'G', 'L', 'M', 'O'];
  return Catalog(
    business: const BusinessInfo(
      name: 'Großes Gasthaus',
      addressLines: ['Probegasse 1', '1010 Wien'],
      vatId: 'ATU00000000',
    ),
    categories: [
      for (var k = 0; k < 40; k++)
        Category(id: 'kategorie-$k', name: 'Kategorie Nummer $k', position: k),
    ],
    items: [
      for (var i = 0; i < 2000; i++)
        Item(
          id: 'artikel-$i',
          name: 'Gericht $i mit Beilage',
          priceCents: 390 + (i * 37) % 2500,
          categoryId: 'kategorie-${i ~/ 50}',
          taxRate: i % 3 == 0 ? TaxRate.normal : TaxRate.reduced1,
          depositCents: i % 10 == 0 ? 30 : 0,
          info: i % 4 == 0 ? 'Hausgemacht, mit Salat der Saison' : null,
          templateId: i.isEven ? 'vorlage-${i % 40}' : null,
          position: i,
          allergens: {letters[i % 6], letters[(i + 2) % 6]},
        ),
    ],
    templates: [
      for (var t = 0; t < 40; t++)
        ModifierTemplate(
          id: 'vorlage-$t',
          name: 'vorlage-$t',
          groups: [
            for (var g = 0; g < 3; g++)
              ModifierGroup(
                id: 'vorlage-$t/$g',
                name: 'Gruppe $g der Vorlage $t',
                min: g == 0 ? 1 : 0,
                max: g == 0 ? 1 : null,
                options: [
                  for (var o = 0; o < 5; o++)
                    ModifierOption(
                      id: 'vorlage-$t/$g/$o',
                      name: 'Option $o aus Gruppe $g',
                      surchargeCents: o * 50,
                      isDefault: g == 0 && o == 0,
                    ),
                ],
              ),
          ],
        ),
    ],
    allergensGiven: {for (var i = 0; i < 2000; i++) 'artikel-$i'},
  );
}

/// Jeder Name der Karte in vier Sprachen.
Map<String, Map<String, String>> bigTranslations(Catalog c) {
  final names = <String>{
    for (final k in c.categories) k.name,
    for (final i in c.items) ...[i.name, ?i.info],
    for (final t in c.templates)
      for (final g in t.groups) ...[g.name, for (final o in g.options) o.name],
  };
  return {
    for (final n in names)
      n: {
        'en': 'English $n',
        'zh': '中文菜名 $n',
        'tr': 'Türkçe $n',
        'ar': 'عربي $n',
      },
  };
}

/// Der Stempel, den die Kassa beim Bestellen prüft (der CommandRunner liest
/// `catalog.current()` und ruft damit die Funktion des Stempels; an der
/// Kassa ist das [menuStampOf]), ist gleich dem, den das Handgerät aus dem
/// empfangenen JSON liest, auch wenn die Schlüssel anders geordnet ankommen.
Future<void> expectSameStamp(RunnerRig rig, RegisterMirror m) async {
  final register = menuStampOf((await rig.shop.catalogRepo.current())!);
  final received =
      jsonDecode(jsonEncode(m.toJson())) as Map<String, dynamic>;
  expect(RegisterMirror.fromJson(received).menuStamp, register);
  final reordered = _reversedKeys(received) as Map<String, dynamic>;
  expect(jsonEncode(reordered), isNot(jsonEncode(received)));
  expect(RegisterMirror.fromJson(reordered).menuStamp, register);
}

/// [json] mit den Schlüsseln jeder Map in umgekehrter Reihenfolge.
Object? _reversedKeys(Object? json) => switch (json) {
  Map<String, dynamic>() => <String, dynamic>{
    for (final k in json.keys.toList().reversed) k: _reversedKeys(json[k]),
  },
  List() => [for (final v in json) _reversedKeys(v)],
  _ => json,
};

/// Eine Karte mit den Randfällen für den Stempel: ein Artikel außer Verkauf
/// zwischen anderen, eine Vorlage, die nur er nutzt, eine Option mit Pfand
/// 0, eine leere Info, eine Kategorie, die stillgelegt wird.
Catalog edgeCatalog() => const Catalog(
  business: BusinessInfo(name: 'Randfall', addressLines: ['Gasse 1']),
  categories: [
    Category(id: 'kat-a', name: 'A', position: 0),
    Category(id: 'kat-b', name: 'B', position: 1),
    Category(id: 'kat-c', name: 'C', position: 2),
  ],
  items: [
    Item(
      id: 'a1',
      name: 'Erster',
      priceCents: 500,
      categoryId: 'kat-a',
      taxRate: TaxRate.reduced1,
      info: '',
      templateId: 'benutzt',
      position: 0,
    ),
    Item(
      id: 'b1',
      name: 'Bald außer Verkauf',
      priceCents: 600,
      categoryId: 'kat-b',
      taxRate: TaxRate.normal,
      templateId: 'unbenutzt',
      position: 1,
    ),
    Item(
      id: 'c1',
      name: 'In stillgelegter Kategorie',
      priceCents: 700,
      categoryId: 'kat-c',
      taxRate: TaxRate.normal,
      depositCents: 30,
      position: 2,
    ),
    Item(
      id: 'a2',
      name: 'Zweiter',
      priceCents: 800,
      categoryId: 'kat-a',
      taxRate: TaxRate.zero,
      position: 3,
    ),
  ],
  templates: [
    ModifierTemplate(
      id: 'unbenutzt',
      name: 'unbenutzt',
      groups: [
        ModifierGroup(
          id: 'unbenutzt/0',
          name: 'Größe',
          min: 1,
          max: 1,
          options: [ModifierOption(id: 'unbenutzt/0/0', name: 'Groß')],
        ),
      ],
    ),
    ModifierTemplate(
      id: 'benutzt',
      name: 'benutzt',
      groups: [
        ModifierGroup(
          id: 'benutzt/0',
          name: 'Becher',
          min: 0,
          max: null,
          options: [
            ModifierOption(
              id: 'benutzt/0/0',
              name: 'Mit Pfand 0',
              depositCents: 0,
              taxRate: TaxRate.normal,
            ),
            ModifierOption(
              id: 'benutzt/0/1',
              name: 'Mit Pfand',
              surchargeCents: 10,
              depositCents: 50,
            ),
          ],
        ),
      ],
    ),
  ],
);
