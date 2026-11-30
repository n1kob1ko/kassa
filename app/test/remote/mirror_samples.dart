// Beispiele für die Tests des Stands am Handgerät (Stufe 4b-1, Task 5).
// Keine Erwartungen.

import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/catalog.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/order_line_snapshot.dart';
import 'package:kassa/domain/wire_file.dart';

/// Eine kleine Speisekarte mit allem, was die Form kennen muss: Adresse,
/// UID, Logo und Fotos (gehen nicht mit), Artikel quer durch die
/// Kategorien, Pfand, Steuersätze, Allergene (nicht erfasst, keine,
/// einige), eine Vorlage mit Pflicht und Aufpreis und eine Vorlage, die nur
/// ein Artikel außer Verkauf nutzt.
Catalog sampleCatalog() => const Catalog(
  business: BusinessInfo(
    name: 'Gasthaus Probe',
    addressLines: ['Hauptstraße 1', '1010 Wien'],
    vatId: 'ATU00000000',
    receiptFooter: 'Danke für den Besuch',
    logo: WireFile(id: 'logo-1', color: '#a0b0c0'),
    logoPath: '/daten/logo.png',
  ),
  categories: [
    Category(id: 'speisen', name: 'Speisen', position: 3),
    Category(id: 'getraenke', name: 'Getränke', position: 7),
  ],
  items: [
    Item(
      id: 'schnitzel',
      name: 'Schnitzel',
      priceCents: 1490,
      categoryId: 'speisen',
      taxRate: TaxRate.reduced1,
      tags: {ItemTag.spicy},
      info: 'mit Salat',
      templateId: 'beilage',
      favorite: true,
      photoPath: '/daten/foto/schnitzel.jpg',
      photoColor: '#a0b0c0',
      position: 1,
      allergens: {'A', 'C', 'G'},
    ),
    Item(
      id: 'bier',
      name: 'Bier',
      priceCents: 450,
      categoryId: 'getraenke',
      taxRate: TaxRate.normal,
      depositCents: 30,
      tags: {ItemTag.vegan},
      position: 2,
    ),
    Item(
      id: 'suppe',
      name: 'Suppe',
      priceCents: 520,
      categoryId: 'speisen',
      taxRate: TaxRate.reduced1,
      position: 4,
    ),
    Item(
      id: 'wasser',
      name: 'Wasser',
      priceCents: 0,
      categoryId: 'getraenke',
      taxRate: TaxRate.zero,
      position: 5,
      allergens: {},
    ),
    Item(
      id: 'alt',
      name: 'Alter Artikel',
      priceCents: 990,
      categoryId: 'speisen',
      taxRate: TaxRate.normal,
      templateId: 'alt-vorlage',
      inSale: false,
      position: 6,
    ),
  ],
  templates: [
    ModifierTemplate(
      id: 'alt-vorlage',
      name: 'alt-vorlage',
      groups: [
        ModifierGroup(
          id: 'alt-vorlage/0',
          name: 'Größe',
          min: 0,
          max: 1,
          options: [ModifierOption(id: 'alt-vorlage/0/0', name: 'Groß')],
        ),
      ],
    ),
    ModifierTemplate(
      id: 'beilage',
      name: 'Beilage',
      groups: [
        ModifierGroup(
          id: 'beilage/0',
          name: 'Beilage',
          min: 1,
          max: 1,
          options: [
            ModifierOption(
              id: 'beilage/0/0',
              name: 'Pommes',
              isDefault: true,
            ),
            ModifierOption(
              id: 'beilage/0/1',
              name: 'Reis',
              surchargeCents: 50,
            ),
          ],
        ),
        ModifierGroup(
          id: 'sossen',
          name: 'Soßen',
          min: 0,
          max: null,
          options: [
            ModifierOption(
              id: 'ketchup',
              name: 'Ketchup',
              surchargeCents: 30,
              taxRate: TaxRate.normal,
              depositCents: 0,
            ),
            ModifierOption(
              id: 'sossen/1',
              name: 'Mayo im Becher',
              surchargeCents: 40,
              depositCents: 20,
            ),
          ],
        ),
      ],
    ),
  ],
);

/// [c] mit jedem Artikel durch [change] geschickt.
Catalog withItems(Catalog c, Item Function(Item) change) => Catalog(
  business: c.business,
  categories: c.categories,
  items: [for (final i in c.items) change(i)],
  templates: c.templates,
);

OrderLine _line(
  String id, {
  required int round,
  required int position,
  required OrderLineSnapshot snapshot,
  required DateTime at,
  required String staffId,
  required String staffName,
  int ordered = 1,
  int cancelled = 0,
  int paid = 0,
  int course = 1,
  int? unitPriceCents,
}) => OrderLine(
  id: id,
  orderId: 'tisch-7',
  roundId: 'runde-$round',
  round: round,
  position: position,
  snapshot: snapshot,
  unitPriceCents: unitPriceCents,
  forKitchen: true,
  course: course,
  orderedQuantity: ordered,
  cancelledQuantity: cancelled,
  paidQuantity: paid,
  createdAt: at,
  staffId: staffId,
  staffName: staffName,
);

/// Tisch 7: zwei Runden, Storno mit zwei Gründen, Bezahltes, ein wartender
/// Gang, Extras mit Pfand, ein Preis, der nicht aus dem Schnappschuss kommt;
/// geöffnet von Anna, zuständig Ben, gesperrt von einer Kartenzahlung, mit
/// Entwurf.
Order sampleOrder() {
  final c = sampleCatalog();
  final opened = DateTime(2026, 11, 30, 18, 2, 3, 456);
  final first = opened.add(const Duration(minutes: 1));
  final second = opened.add(const Duration(minutes: 40, milliseconds: 7));
  const schnitzel = OrderLineSnapshot(
    itemId: 'schnitzel',
    name: 'Schnitzel',
    info: 'mit Salat',
    priceCents: 1490,
    taxRate: TaxRate.reduced1,
    depositCents: 0,
    categoryId: 'speisen',
    options: [
      OrderOptionSnapshot(
        id: 'beilage/0/1',
        groupName: 'Beilage',
        name: 'Reis',
        surchargeCents: 50,
      ),
      OrderOptionSnapshot(
        id: 'sossen/1',
        groupName: 'Soßen',
        name: 'Mayo im Becher',
        surchargeCents: 40,
        taxRate: TaxRate.normal,
        depositCents: 20,
      ),
    ],
  );
  const bier = OrderLineSnapshot(
    itemId: 'bier',
    name: 'Bier',
    priceCents: 450,
    taxRate: TaxRate.normal,
    depositCents: 30,
    categoryId: 'getraenke',
  );
  const suppe = OrderLineSnapshot(
    itemId: 'suppe',
    name: 'Suppe',
    priceCents: 520,
    taxRate: TaxRate.reduced1,
    depositCents: 0,
    categoryId: 'speisen',
  );
  return Order(
    id: 'tisch-7',
    kind: OrderKind.table,
    number: 7,
    state: OrderState.open,
    openedAt: opened,
    openedById: 'anna',
    openedByName: 'Anna',
    ownerId: 'ben',
    ownerName: 'Ben',
    lines: [
      _line(
        'z1',
        round: 1,
        position: 0,
        snapshot: bier,
        at: first,
        staffId: 'anna',
        staffName: 'Anna',
        ordered: 4,
        cancelled: 1,
        paid: 2,
      ),
      _line(
        'z2',
        round: 1,
        position: 1,
        snapshot: schnitzel,
        at: first,
        staffId: 'anna',
        staffName: 'Anna',
        ordered: 2,
        course: 2,
      ),
      _line(
        'z3',
        round: 2,
        position: 0,
        snapshot: suppe,
        at: second,
        staffId: 'ben',
        staffName: 'Ben',
        course: 3,
        unitPriceCents: 480,
      ),
      _line(
        'z4',
        round: 2,
        position: 1,
        snapshot: suppe,
        at: second,
        staffId: 'ben',
        staffName: 'Ben',
        ordered: 2,
        cancelled: 2,
        course: 3,
      ),
    ],
    draft: const Cart.empty().add(c.item('bier')),
    lockedByPaymentId: 'zahlung-77',
    interimCurrent: true,
    cancelReasons: const {
      'z1': [CancelReason.wrongEntry],
      'z4': [CancelReason.guestDeclined, CancelReason.soldOut],
    },
    courseCalled: 2,
  );
}
