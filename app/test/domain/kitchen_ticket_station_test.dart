import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/catalog.dart' show TaxRate;
import 'package:kassa/domain/kitchen_ticket.dart';
import 'package:kassa/domain/menu_dictionary.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/order_line_snapshot.dart';
import 'package:kassa/domain/receipt.dart';
import 'package:kassa/domain/station.dart';
import 'package:kassa/ui/kitchen_texts.dart';

import '../support/demo_fixtures.dart';
import '../support/orders.dart';
import '../support/sales.dart';
import '../support/stations.dart';

final _de = kitchenTextsFor(AppLanguage.de);
const _dictionary = MenuDictionary({});
final _time = DateTime(2026, 11, 29, 19, 5);

void main() {
  late TestShop shop;
  late OrderRepository orders;

  setUp(() async {
    shop = await TestShop.open();
    orders = OrderRepository(shop.db, shop.clock, shop.days);
  });
  tearDown(() => shop.close());

  /// Die Bar gibt es; die Getränke gehören zu ihr.
  Future<void> bar() => SettingsRepository(shop.db)
      .save(withBar(const RegisterSettings(), categories: {cola.categoryId}));

  KitchenTicket? round(
    Order order, {
    String? station,
    int? courseCalledThen,
    int n = 1,
  }) {
    if (station == null && courseCalledThen == null) {
      return buildRoundTicket(
        order,
        n,
        language: AppLanguage.de,
        texts: _de,
        dictionary: _dictionary,
        time: _time,
        staffName: 'Kellner',
      );
    }
    return buildRoundTicket(
      order,
      n,
      language: AppLanguage.de,
      texts: _de,
      dictionary: _dictionary,
      time: _time,
      staffName: 'Kellner',
      station: station ?? kitchenStation,
      courseCalledThen: courseCalledThen ?? 1,
    );
  }

  List<(int, String, String?)> rows(KitchenTicket t) => [
    for (final l in t.lines) (l.quantity, l.name, l.heading),
  ];

  test('Tisch 5 mit Gängen, Station kitchen: Huhn Bowl mit heading '
      '"2. GANG: WARTEN", Cola fehlt', () async {
    await bar();
    final order = await placeWithCourses(orders);
    final t = round(order, station: kitchenStation)!;
    expect(t.title, 'KÜCHE');
    expect(rows(t), [(1, 'Huhn Bowl', '2. GANG: WARTEN')]);
  });

  test('Station kitchen ohne Bar: sofort zuerst, dann der wartende Gang mit '
      'Überschrift an seiner ersten Zeile', () async {
    await SettingsRepository(shop.db).save(const RegisterSettings());
    final order = await placeWithCourses(orders);
    final t = round(order, station: kitchenStation)!;
    expect(rows(t), [
      (1, 'Cola 0,33 l', null),
      (1, 'Huhn Bowl', '2. GANG: WARTEN'),
    ]);
  });

  test('derselbe Zettel mit courseCalledThen 2: keine Überschrift', () async {
    await bar();
    final order = await placeWithCourses(orders);
    final t = round(order, station: kitchenStation, courseCalledThen: 2)!;
    expect(rows(t), [(1, 'Huhn Bowl', null)]);
  });

  test('Station bar: title "BAR", nur Cola; Station bar ohne Zeile in der '
      'Runde: null', () async {
    await bar();
    final order = await placeWithCourses(orders);
    final t = round(order, station: 'bar')!;
    expect(t.title, 'BAR');
    expect(rows(t), [(1, 'Cola 0,33 l', null)]);
    final other = await orders.placeRound(
      orderId: 'o2',
      kind: OrderKind.table,
      number: 6,
      roundId: 'o2-r1',
      lines: const Cart.empty().add(teigtaschen),
      staff: orderStaff,
      kitchenOn: true,
      kitchenSkipCategories: const {},
    );
    expect(round(other.order, station: 'bar'), isNull);
  });

  test('mehrere wartende Gänge: aufsteigend, je Gang eine Überschrift', () {
    final order = _orderOf([
      _line('a', 'Suppe', course: 3),
      _line('b', 'Salat', course: 1),
      _line('c', 'Steak', course: 2),
      _line('d', 'Torte', course: 3),
    ]);
    final t = round(order, station: kitchenStation)!;
    expect(rows(t), [
      (1, 'Salat', null),
      (1, 'Steak', '2. GANG: WARTEN'),
      (1, 'Suppe', '3. GANG: WARTEN'),
      (1, 'Torte', null),
    ]);
  });

  test('ohne neue Parameter: Zettel gleich dem aus 1.13.0', () async {
    await SettingsRepository(shop.db).save(const RegisterSettings());
    final order = await tisch5(orders);
    final t = buildRoundTicket(
      order,
      1,
      language: AppLanguage.de,
      texts: _de,
      dictionary: _dictionary,
      time: _time,
      staffName: 'Kellner',
    )!;
    expect(t.kind, KitchenTicketKind.order);
    expect(t.title, 'KÜCHE');
    expect(t.banner, isNull);
    expect(t.number, isNull);
    expect(t.note, isNull);
    expect(t.orderName, 'Tisch 5');
    expect(t.time, _time);
    expect(t.staffName, 'Kellner');
    expect(rows(t), [(2, 'Cola 0,33 l', null), (1, 'Huhn Bowl', null)]);
    expect(t.lines[1].options, ['XXL', 'Nudeln']);
    final copy = buildRoundTicket(
      order,
      2,
      language: AppLanguage.de,
      texts: _de,
      dictionary: _dictionary,
      time: _time,
      staffName: 'Kellner',
      copy: true,
    )!;
    expect(copy.kind, KitchenTicketKind.copy);
    expect(copy.banner, 'KOPIE');
    expect(rows(copy), [(1, 'Teigtaschen', null)]);
  });

  test('buildCallTicket: kind call, banner "ABRUF", note "2. Gang", Menge '
      'aus lines, orderName "Tisch 5"', () async {
    await SettingsRepository(shop.db).save(const RegisterSettings());
    final order = await placeWithCourses(orders);
    final bowl = lineOfItem(order, 'huhn-bowl');
    final t = buildCallTicket(
      order,
      course: 2,
      lines: [(line: bowl, quantity: 1)],
      station: kitchenStation,
      language: AppLanguage.de,
      texts: _de,
      dictionary: _dictionary,
      time: _time,
      staffName: 'Anna',
    )!;
    expect(t.kind, KitchenTicketKind.call);
    expect(t.title, 'KÜCHE');
    expect(t.banner, 'ABRUF');
    expect(t.note, '2. Gang');
    expect(t.orderName, 'Tisch 5');
    expect(t.number, isNull);
    expect(t.time, _time);
    expect(t.staffName, 'Anna');
    expect(rows(t), [(1, 'Huhn Bowl', null)]);
    expect(t.lines.single.options, ['XXL', 'Nudeln']);
  });

  test('buildCallTicket nimmt die Menge aus dem Eintrag, nicht die bestellte, '
      'und lässt Menge 0 weg', () async {
    await SettingsRepository(shop.db).save(const RegisterSettings());
    final order = await placeWithCourses(orders);
    final bowl = lineOfItem(order, 'huhn-bowl');
    final cola = lineOfItem(order, 'cola');
    final t = buildCallTicket(
      order,
      course: 2,
      lines: [(line: cola, quantity: 0), (line: bowl, quantity: 3)],
      station: kitchenStation,
      language: AppLanguage.de,
      texts: _de,
      dictionary: _dictionary,
      time: _time,
      staffName: 'Anna',
    )!;
    expect(rows(t), [(3, 'Huhn Bowl', null)]);
  });

  test('buildCallTicket ohne Zeile dieser Station: null', () async {
    await bar();
    final order = await placeWithCourses(orders);
    final bowl = lineOfItem(order, 'huhn-bowl');
    expect(
      buildCallTicket(
        order,
        course: 2,
        lines: [(line: bowl, quantity: 1)],
        station: 'bar',
        language: AppLanguage.de,
        texts: _de,
        dictionary: _dictionary,
        time: _time,
        staffName: 'Anna',
      ),
      isNull,
    );
  });

  test(
    'buildCancelTicket und buildMoveTicket tragen den Titel der Station',
    () async {
      await bar();
      final order = await placeWithCourses(orders);
      final colaLine = lineOfItem(order, 'cola');
      final bowl = lineOfItem(order, 'huhn-bowl');
      KitchenTicket? cancel(String station) => buildCancelTicket(
        order,
        [(line: colaLine, quantity: 1), (line: bowl, quantity: 1)],
        language: AppLanguage.de,
        texts: _de,
        dictionary: _dictionary,
        time: _time,
        staffName: 'Anna',
        station: station,
      );
      final bar0 = cancel('bar')!;
      expect(bar0.title, 'BAR');
      expect(bar0.banner, 'STORNO');
      expect(rows(bar0), [(1, 'Cola 0,33 l', null)]);
      final kitchen = cancel(kitchenStation)!;
      expect(kitchen.title, 'KÜCHE');
      expect(rows(kitchen), [(1, 'Huhn Bowl', null)]);
      expect(cancel('grill'), isNull);

      final move = buildMoveTicket(
        fromName: 'Tisch 5',
        toName: 'Tisch 8',
        language: AppLanguage.de,
        texts: _de,
        time: _time,
        staffName: 'Anna',
        station: 'bar',
      );
      expect(move.title, 'BAR');
      expect(move.note, 'Tisch 5 ist jetzt Tisch 8');
      expect(
        buildMoveTicket(
          fromName: 'Tisch 5',
          toName: 'Tisch 8',
          language: AppLanguage.de,
          texts: _de,
          time: _time,
          staffName: 'Anna',
        ).title,
        'KÜCHE',
      );
    },
  );

  test('kitchenTextsFor: station, courseHold, call, course in de, en, zh, tr, '
      'ar nicht leer und je Sprache verschieden von de', () {
    const names = {'bar', 'pizza', 'sushi', 'grill', 'dessert'};
    final de = kitchenTextsFor(AppLanguage.de);
    expect(de.station(kitchenStation), de.title);
    expect(de.station('cold'), 'KALTE KÜCHE');
    expect(de.station('schank'), 'SCHANK');
    expect(de.station('kitchen2'), 'KÜCHE 2');
    expect(de.courseHold(2), '2. GANG: WARTEN');
    expect(de.call, 'ABRUF');
    expect(de.course(2), '2. Gang');
    for (final language in [
      AppLanguage.en,
      AppLanguage.zh,
      AppLanguage.tr,
      AppLanguage.ar,
    ]) {
      final t = kitchenTextsFor(language);
      expect(t.station(kitchenStation), t.title, reason: '$language');
      for (final key in stationKeys) {
        expect(t.station(key), isNotEmpty, reason: '$language $key');
        if (!names.contains(key)) {
          expect(t.station(key), isNot(de.station(key)), reason: '$language');
        }
      }
      expect(t.courseHold(2), isNotEmpty);
      expect(t.courseHold(2), isNot(de.courseHold(2)), reason: '$language');
      expect(t.courseHold(2), contains('2'), reason: '$language');
      expect(t.call, isNotEmpty);
      expect(t.call, isNot(de.call), reason: '$language');
      expect(t.course(2), isNot(de.course(2)), reason: '$language');
      expect(t.course(2), contains('2'), reason: '$language');
    }
    expect(kitchenTextsFor(AppLanguage.en).call, 'FIRE');
    expect(kitchenTextsFor(AppLanguage.zh).call, '起菜');
    expect(kitchenTextsFor(AppLanguage.tr).call, 'HAZIRLA');
    expect(kitchenTextsFor(AppLanguage.ar).call, 'ابدأ');
  });

  test('unbekannter Schlüssel: Text der Oberfläche und des Zettels gleich', () {
    expect(kitchenTextsFor(AppLanguage.de).station('xyz'), 'XYZ');
    expect(
      const KitchenTexts(
        title: 'T',
        voided: 'V',
        copy: 'C',
        sample: 'S',
      ).station('xyz'),
      'XYZ',
    );
  });

  test('Bon aus dem Imbiss mit Cola und Bowl, routing mit bar: Zettel bar hat '
      'nur Cola, Zettel kitchen nur Bowl', () {
    final r = _receipt([
      _receiptLine(cola.id, 'Cola', 2),
      _receiptLine(huhnBowl.id, 'Huhn Bowl', 1),
    ]);
    final routing = StationRouting(
      printing: const {kitchenStation, 'bar'},
      categoryStations: {cola.categoryId: 'bar'},
    );
    KitchenTicket? ticket(String station) => buildKitchenTicket(
      r,
      language: AppLanguage.de,
      texts: _de,
      dictionary: _dictionary,
      categoryOfItem: {
        cola.id: cola.categoryId,
        huhnBowl.id: huhnBowl.categoryId,
      },
      skipCategories: const {},
      routing: routing,
      station: station,
    );
    final bar = ticket('bar')!;
    expect(bar.title, 'BAR');
    expect(rows(bar), [(2, 'Cola', null)]);
    final kitchen = ticket(kitchenStation)!;
    expect(kitchen.title, 'KÜCHE');
    expect(rows(kitchen), [(1, 'Huhn Bowl', null)]);
    expect(ticket('grill'), isNull);
  });

  test('sampleKitchenTicket mit routing: nur Artikel der Station, Titel der '
      'Station', () {
    final routing = StationRouting(
      printing: const {kitchenStation, 'bar'},
      categoryStations: {cola.categoryId: 'bar'},
    );
    final t = sampleKitchenTicket(
      catalog,
      language: AppLanguage.de,
      texts: _de,
      dictionary: _dictionary,
      skipCategories: const {},
      now: _time,
      routing: routing,
      station: 'bar',
    );
    expect(t.title, 'BAR');
    expect(t.kind, KitchenTicketKind.sample);
    expect(t.lines.map((l) => l.name), everyElement(isNot('Huhn Bowl')));
    expect(
      sampleKitchenTicket(
        catalog,
        language: AppLanguage.de,
        texts: _de,
        dictionary: _dictionary,
        skipCategories: const {},
        now: _time,
      ).title,
      'KÜCHE',
    );
  });
}

Order _orderOf(List<OrderLine> lines) => Order(
  id: 'o',
  kind: OrderKind.table,
  number: 5,
  state: OrderState.open,
  openedAt: _time,
  openedById: 's',
  openedByName: 'Kellner',
  lines: lines,
);

OrderLine _line(String id, String name, {required int course}) => OrderLine(
  id: id,
  orderId: 'o',
  roundId: 'r',
  round: 1,
  position: 0,
  snapshot: OrderLineSnapshot(
    itemId: id,
    name: name,
    categoryId: 'kueche',
    priceCents: 100,
    taxRate: TaxRate.normal,
    depositCents: 0,
  ),
  forKitchen: true,
  course: course,
  orderedQuantity: 1,
  createdAt: _time,
  staffId: 's',
  staffName: 'Kellner',
);

ReceiptLine _receiptLine(String itemId, String name, int quantity) =>
    ReceiptLine(
      position: 0,
      itemId: itemId,
      name: name,
      unitPriceCents: 500,
      quantity: quantity,
      unitDepositCents: 0,
      options: const [],
    );

Receipt _receipt(List<ReceiptLine> lines) => Receipt(
  id: 'r-1',
  number: 128,
  createdAt: _time,
  staffId: 's1',
  staffName: 'Ayşe',
  businessDayId: 'd1',
  kind: ReceiptKind.sale,
  lines: lines,
  payments: const [],
  goodsCents: 0,
  depositCents: 0,
  totalCents: 0,
);
