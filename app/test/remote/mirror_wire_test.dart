// Stufe 4b-1, Task 5: Speisekarte und Bestellung in der Form für das
// Handgerät (Spec 5.1, 5.5).

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/domain/catalog.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/order_line_snapshot.dart';
import 'package:kassa/remote/mirror_wire.dart';

import 'mirror_samples.dart';

void main() {
  group('catalogToWire', () {
    test(
      'catalogToWire und zurück: Artikel, Preise, Pfand, Steuersatz, Extras '
      'mit Aufpreis und Pflicht, Allergene, Reihenfolge sind gleich; kein '
      'Foto, keine Adresse, keine UID im JSON',
      () {
        final c = sampleCatalog();
        final wire = catalogToWire(c);
        final text = jsonEncode(wire);
        final back = catalogFromWire(
          jsonDecode(text) as Map<String, dynamic>,
        );

        expect(back.businessName, 'Gasthaus Probe');
        expect(back.business.addressLines, isEmpty);
        expect(back.business.vatId, isNull);
        for (final secret in [
          'Hauptstraße',
          'ATU',
          'foto',
          '.jpg',
          '#a0b0c0',
          'Danke',
        ]) {
          expect(text, isNot(contains(secret)), reason: secret);
        }

        expect(
          [for (final k in back.categories) (k.id, k.name)],
          [for (final k in c.categories) (k.id, k.name)],
        );
        // Nur Artikel im Verkauf, in derselben Reihenfolge.
        final inSale = [for (final i in c.items) if (i.inSale) i];
        expect([for (final i in back.items) i.id], [
          for (final i in inSale) i.id,
        ]);
        expect(back.items.map((i) => i.id), isNot(contains('alt')));
        for (final (a, b) in [
          for (var n = 0; n < inSale.length; n++) (inSale[n], back.items[n]),
        ]) {
          expect(b.name, a.name);
          expect(b.priceCents, a.priceCents);
          expect(b.depositCents, a.depositCents);
          expect(b.taxRate, a.taxRate);
          expect(b.categoryId, a.categoryId);
          expect(b.tags, a.tags);
          expect(b.info, a.info);
          expect(b.templateId, a.templateId);
          expect(b.favorite, a.favorite);
          expect(b.allergens, a.allergens);
          expect(b.inSale, isTrue);
          expect(b.photoPath, isNull);
          expect(b.photoColor, isNull);
        }
        expect(back.item('suppe').allergens, isNull);
        expect(back.item('wasser').allergens, isEmpty);
        expect(back.item('schnitzel').allergens, {'A', 'C', 'G'});

        // Nur die Vorlage, die ein Artikel im Verkauf nutzt.
        expect([for (final t in back.templates) t.id], ['beilage']);
        final want = c.templates.firstWhere((t) => t.id == 'beilage');
        final got = back.templates.single;
        expect(got.name, want.name);
        expect(got.groups.length, want.groups.length);
        for (var g = 0; g < want.groups.length; g++) {
          final wg = want.groups[g], gg = got.groups[g];
          expect((gg.id, gg.name, gg.min, gg.max), (
            wg.id,
            wg.name,
            wg.min,
            wg.max,
          ));
          expect(
            [
              for (final o in gg.options)
                (
                  o.id,
                  o.name,
                  o.surchargeCents,
                  o.isDefault,
                  o.taxRate,
                  o.depositCents,
                ),
            ],
            [
              for (final o in wg.options)
                (
                  o.id,
                  o.name,
                  o.surchargeCents,
                  o.isDefault,
                  o.taxRate,
                  o.depositCents,
                ),
            ],
          );
        }
        // Zurück und wieder hin ergibt dasselbe JSON.
        expect(jsonEncode(catalogToWire(back)), text);
      },
    );

    test('menuStampOf: gleich für dieselbe Speisekarte; anders nach Preis, '
        'Name, neuem Artikel, "nicht im Verkauf", geändertem Extra; gleich '
        'nach "ausverkauft"', () {
      final c = sampleCatalog();
      final stamp = menuStampOf(c);
      expect(stamp, matches(RegExp(r'^[0-9a-f]{16}$')));
      expect(menuStampOf(sampleCatalog()), stamp);
      // Was das Handgerät nicht bekommt, ändert den Stempel nicht.
      expect(
        menuStampOf(
          withItems(c, (i) => i.id == 'schnitzel'
              ? i.copyWith(photoPath: '/neu.jpg')
              : i),
        ),
        stamp,
      );

      final changed = <String, Catalog>{
        'Preis': withItems(
          c,
          (i) => i.id == 'schnitzel' ? i.copyWith(priceCents: 1590) : i,
        ),
        'Name': withItems(
          c,
          (i) => i.id == 'schnitzel' ? i.copyWith(name: 'Schnitzel neu') : i,
        ),
        'neuer Artikel': Catalog(
          business: c.business,
          categories: c.categories,
          items: [
            ...c.items,
            const Item(
              id: 'neu',
              name: 'Neu',
              priceCents: 100,
              categoryId: 'speisen',
              taxRate: TaxRate.reduced1,
              position: 99,
            ),
          ],
          templates: c.templates,
        ),
        'nicht im Verkauf': withItems(
          c,
          (i) => i.id == 'suppe' ? i.copyWith(inSale: false) : i,
        ),
        'Extra': Catalog(
          business: c.business,
          categories: c.categories,
          items: c.items,
          templates: [
            for (final t in c.templates)
              t.id != 'beilage'
                  ? t
                  : ModifierTemplate(
                      id: t.id,
                      name: t.name,
                      groups: [
                        for (final g in t.groups)
                          ModifierGroup(
                            id: g.id,
                            name: g.name,
                            min: g.min,
                            max: g.max,
                            options: [
                              for (final o in g.options)
                                ModifierOption(
                                  id: o.id,
                                  name: o.name,
                                  surchargeCents: o.surchargeCents + 10,
                                  isDefault: o.isDefault,
                                  taxRate: o.taxRate,
                                  depositCents: o.depositCents,
                                ),
                            ],
                          ),
                      ],
                    ),
          ],
        ),
      };
      for (final e in changed.entries) {
        expect(menuStampOf(e.value), isNot(stamp), reason: e.key);
      }
      // "Ausverkauft" liegt nicht in der Speisekarte: dieselbe Karte.
      expect(menuStampOf(sampleCatalog()), stamp);
    });
  });

  group('orderToWire', () {
    test('orderToWire und zurück: Zeilen, Mengen (bestellt, storniert, '
        'bezahlt), Gang, abgerufener Gang, Gründe, zuständige Person, '
        'gesperrt; openCents, waitingCourses, rounds rechnen gleich wie am '
        'Original', () {
      final o = sampleOrder();
      final text = jsonEncode(orderToWire(o));
      expect(text, isNot(contains('zahlung-77')));
      expect(text, isNot(contains('draft')));
      final back = orderFromWire(jsonDecode(text) as Map<String, dynamic>);

      expect(back.id, o.id);
      expect(back.kind, o.kind);
      expect(back.number, o.number);
      expect(back.state, OrderState.open);
      expect(back.openedAt, o.openedAt);
      expect((back.openedById, back.openedByName), ('anna', 'Anna'));
      expect((back.ownerId, back.ownerName), ('ben', 'Ben'));
      expect(back.lockedByPaymentId, 'locked');
      expect(back.isLocked, isTrue);
      expect(back.draft.isEmpty, isTrue);
      expect(back.interimCurrent, o.interimCurrent);
      expect(back.courseCalled, 2);
      expect(back.cancelReasons, o.cancelReasons);

      expect(back.lines.length, o.lines.length);
      for (var n = 0; n < o.lines.length; n++) {
        final a = o.lines[n], b = back.lines[n];
        expect(b.id, a.id);
        expect(b.orderId, o.id);
        expect((b.roundId, b.round, b.position), (
          a.roundId,
          a.round,
          a.position,
        ));
        expect(b.snapshot.itemId, a.snapshot.itemId);
        expect(b.snapshot.name, a.snapshot.name);
        expect(b.snapshot.info, a.snapshot.info);
        expect(b.snapshot.priceCents, a.snapshot.priceCents);
        expect(b.snapshot.taxRate, a.snapshot.taxRate);
        expect(b.snapshot.depositCents, a.snapshot.depositCents);
        expect(
          [for (final x in b.snapshot.options) jsonEncode(x.toJson())],
          [for (final x in a.snapshot.options) jsonEncode(x.toJson())],
        );
        expect((b.unitPriceCents, b.unitDepositCents), (
          a.unitPriceCents,
          a.unitDepositCents,
        ));
        expect((b.forKitchen, b.station, b.course), (
          a.forKitchen,
          a.station,
          a.course,
        ));
        expect(
          (b.orderedQuantity, b.cancelledQuantity, b.paidQuantity),
          (a.orderedQuantity, a.cancelledQuantity, a.paidQuantity),
        );
        expect(b.createdAt, a.createdAt);
        expect((b.staffId, b.staffName), (a.staffId, a.staffName));
      }

      expect(back.openCents, o.openCents);
      expect(back.openDepositCents, o.openDepositCents);
      expect(back.waitingCourses, o.waitingCourses);
      expect(back.hasOpen, o.hasOpen);
      expect(
        [
          for (final r in back.rounds)
            (r.number, r.at, r.staffName, r.lines.map((l) => l.id).join(',')),
        ],
        [
          for (final r in o.rounds)
            (r.number, r.at, r.staffName, r.lines.map((l) => l.id).join(',')),
        ],
      );
      // Zurück und wieder hin ergibt dasselbe JSON.
      expect(jsonEncode(orderToWire(back)), text);
    });

    test('eine Bestellung nur mit Entwurf steht ohne Zeilen darin, ohne '
        'Sperre, an der Theke', () {
      final o = Order(
        id: 'theke-1',
        kind: OrderKind.counter,
        number: 3,
        state: OrderState.open,
        openedAt: DateTime(2026, 11, 30, 18, 5),
        openedById: 'anna',
        openedByName: 'Anna',
        lines: const [],
      );
      final back = orderFromWire(
        jsonDecode(jsonEncode(orderToWire(o))) as Map<String, dynamic>,
      );
      expect((back.kind, back.number), (OrderKind.counter, 3));
      expect(back.lines, isEmpty);
      expect(back.lockedByPaymentId, isNull);
      expect((back.ownerId, back.ownerName), ('anna', 'Anna'));
      expect(back.courseCalled, 1);
    });
  });

  test('ein unlesbares Feld wirft FormatException', () {
    final good = orderToWire(sampleOrder());
    expect(
      () => orderFromWire({...good, 'n': 'fünf'}),
      throwsFormatException,
    );
    expect(
      () => catalogFromWire({...catalogToWire(sampleCatalog()), 'i': 7}),
      throwsFormatException,
    );
  });

  test('die Station und "nicht in die Küche" bleiben', () {
    final line = OrderLine(
      id: 'z',
      orderId: 'o',
      roundId: 'r',
      round: 1,
      position: 0,
      snapshot: const OrderLineSnapshot(
        itemId: 'bier',
        name: 'Bier',
        priceCents: 450,
        taxRate: TaxRate.normal,
        depositCents: 0,
        categoryId: 'getraenke',
      ),
      forKitchen: true,
      station: 'bar',
      orderedQuantity: 1,
      createdAt: DateTime(2026, 11, 30, 19),
      staffId: 'anna',
      staffName: 'Anna',
    );
    final o = Order(
      id: 'o',
      kind: OrderKind.table,
      number: 99,
      state: OrderState.open,
      openedAt: DateTime(2026, 11, 30, 19),
      openedById: 'anna',
      openedByName: 'Anna',
      lines: [
        line,
        OrderLine(
          id: 'y',
          orderId: 'o',
          roundId: 'r',
          round: 1,
          position: 1,
          snapshot: line.snapshot,
          forKitchen: false,
          orderedQuantity: 1,
          createdAt: line.createdAt,
          staffId: 'anna',
          staffName: 'Anna',
        ),
      ],
    );
    final back = orderFromWire(
      jsonDecode(jsonEncode(orderToWire(o))) as Map<String, dynamic>,
    );
    expect(back.number, 99);
    expect([for (final l in back.lines) (l.forKitchen, l.station)], [
      (true, 'bar'),
      (false, ''),
    ]);
  });
}
