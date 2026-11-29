import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/kitchen_ticket.dart';
import 'package:kassa/domain/menu_dictionary.dart';
import 'package:kassa/domain/order.dart';

import '../support/demo_fixtures.dart';
import '../support/orders.dart';
import '../support/sales.dart';

const _de = KitchenTexts(
  title: 'KÜCHE',
  voided: 'STORNO',
  copy: 'KOPIE',
  sample: 'PROBE',
  table: _tischDe,
  counter: _theke,
  movedTo: _jetztDe,
);

const _zh = KitchenTexts(
  title: '厨房',
  voided: '作废',
  copy: '副本',
  sample: '测试',
  table: _tischZh,
  counter: _thekeZh,
  movedTo: _jetztZh,
);

String _tischDe(int n) => 'Tisch $n';
String _theke(int n) => 'Theke $n';
String _jetztDe(String from, String to) => '$from ist jetzt $to';
String _tischZh(int n) => '桌 $n';
String _thekeZh(int n) => '柜台 $n';
String _jetztZh(String from, String to) => '$from 现在是 $to';

const _dictionary = MenuDictionary({
  'Teigtaschen': {'zh': '饺子'},
  'Cola': {'zh': '可乐'},
});

final _time = DateTime(2026, 11, 29, 19, 5);

void main() {
  late TestShop shop;
  late OrderRepository orders;

  setUp(() async {
    shop = await TestShop.open();
    orders = OrderRepository(shop.db, shop.clock, shop.days);
  });
  tearDown(() => shop.close());

  KitchenTicket? round(
    Order order,
    int n, {
    KitchenTexts texts = _de,
    AppLanguage language = AppLanguage.de,
    bool copy = false,
  }) => buildRoundTicket(
    order,
    n,
    language: language,
    texts: texts,
    dictionary: _dictionary,
    time: _time,
    staffName: 'Kellner',
    copy: copy,
  );

  test('Runde 2 von Tisch 5: nur Teigtaschen, orderName "Tisch 5", number '
      'null, kein Banner', () async {
    final order = await tisch5(orders);
    final t = round(order, 2)!;
    expect(t.kind, KitchenTicketKind.order);
    expect(t.orderName, 'Tisch 5');
    expect(t.number, isNull);
    expect(t.banner, isNull);
    expect(t.note, isNull);
    expect(t.title, 'KÜCHE');
    expect(t.time, _time);
    expect(t.staffName, 'Kellner');
    expect(
      [for (final l in t.lines) (l.quantity, l.name)],
      [(1, 'Teigtaschen')],
    );
  });

  test(
    'Runde 1: Optionen stehen bei der Zeile, Menge ist die bestellte',
    () async {
      final order = await tisch5(orders);
      final t = round(order, 1)!;
      final cola = t.lines.firstWhere((l) => l.name.startsWith('Cola'));
      expect(cola.quantity, 2);
      final bowl = t.lines.firstWhere((l) => l.name == 'Huhn Bowl');
      expect(bowl.options, ['XXL', 'Nudeln']);
    },
  );

  test('Runde nur mit Getränken ohne Küche: null', () async {
    final placed = await orders.placeRound(
      orderId: 'o1',
      kind: OrderKind.table,
      number: 3,
      roundId: 'r1',
      lines: const Cart.empty().add(cola),
      staff: orderStaff,
      kitchenOn: true,
      kitchenSkipCategories: {cola.categoryId},
    );
    expect(placed.slip, isNull);
    expect(round(placed.order, 1), isNull);
    expect(round(placed.order, 7), isNull);
  });

  test(
    'Küchensprache zh: orderName "桌 5", Zeilen aus dem Wörterbuch',
    () async {
      final order = await tisch5(orders);
      final t = round(order, 2, texts: _zh, language: AppLanguage.zh)!;
      expect(t.language, AppLanguage.zh);
      expect(t.title, '厨房');
      expect(t.orderName, '桌 5');
      expect(t.lines.single.name, '饺子');
    },
  );

  test('Theke 3 heißt in der Küchensprache "Theke 3"', () async {
    final placed = await orders.placeRound(
      orderId: 'o2',
      kind: OrderKind.counter,
      number: 3,
      roundId: 'r1',
      lines: const Cart.empty().add(teigtaschen),
      staff: orderStaff,
      kitchenOn: true,
      kitchenSkipCategories: const {},
    );
    expect(round(placed.order, 1)!.orderName, 'Theke 3');
  });

  test('Kopie einer Runde: Banner KOPIE, Art copy', () async {
    final order = await tisch5(orders);
    final t = round(order, 2, copy: true)!;
    expect(t.kind, KitchenTicketKind.copy);
    expect(t.banner, 'KOPIE');
    expect(t.orderName, 'Tisch 5');
  });

  test('Storno 1 Cola: Banner STORNO, Menge 1', () async {
    final order = await tisch5(orders);
    final colaLine = lineOfItem(order, cola.id);
    final t = buildCancelTicket(
      order,
      [(line: colaLine, quantity: 1)],
      language: AppLanguage.de,
      texts: _de,
      dictionary: _dictionary,
      time: _time,
      staffName: 'Chef',
    )!;
    expect(t.kind, KitchenTicketKind.voided);
    expect(t.banner, 'STORNO');
    expect(t.orderName, 'Tisch 5');
    expect(t.number, isNull);
    expect(t.staffName, 'Chef');
    expect(
      [for (final l in t.lines) (l.quantity, l.name)],
      [(1, 'Cola 0,33 l')],
    );
  });

  test('Storno: Zeilen ohne Küche kommen nicht auf den Zettel, keine Zeile '
      'für die Küche: null', () async {
    final placed = await orders.placeRound(
      orderId: 'o3',
      kind: OrderKind.table,
      number: 4,
      roundId: 'r1',
      lines: const Cart.empty().add(cola).add(teigtaschen),
      staff: orderStaff,
      kitchenOn: true,
      kitchenSkipCategories: {cola.categoryId},
    );
    final colaLine = lineOfItem(placed.order, cola.id);
    final taschen = lineOfItem(placed.order, teigtaschen.id);
    KitchenTicket? cancel(List<({OrderLine line, int quantity})> l) =>
        buildCancelTicket(
          placed.order,
          l,
          language: AppLanguage.de,
          texts: _de,
          dictionary: _dictionary,
          time: _time,
          staffName: 'Chef',
        );
    expect(cancel([(line: colaLine, quantity: 1)]), isNull);
    final both = cancel([
      (line: colaLine, quantity: 1),
      (line: taschen, quantity: 1),
    ])!;
    expect([for (final l in both.lines) l.name], ['Teigtaschen']);
  });

  test('Kategorie nach dem Bestellen auf "ohne Küche" gestellt: der '
      'Storno-Zettel kommt trotzdem (forKitchen der Zeile)', () async {
    final order = await tisch5(orders);
    // Die Zeile wurde für die Küche bestellt; die Speisekarte kennt dazu
    // nichts mehr im Zettel: nur die Zeile entscheidet.
    final taschen = lineOfItem(order, teigtaschen.id);
    expect(taschen.forKitchen, isTrue);
    final t = buildCancelTicket(
      order,
      [(line: taschen, quantity: 1)],
      language: AppLanguage.de,
      texts: _de,
      dictionary: _dictionary,
      time: _time,
      staffName: 'Chef',
    );
    expect(t, isNotNull);
    expect(t!.lines.single.name, 'Teigtaschen');
  });

  test('Tischwechsel: kind moved, note "Tisch 5 ist jetzt Tisch 8"', () {
    final t = buildMoveTicket(
      fromName: 'Tisch 5',
      toName: 'Tisch 8',
      language: AppLanguage.de,
      texts: _de,
      time: _time,
      staffName: 'Kellner',
    );
    expect(t.kind, KitchenTicketKind.moved);
    expect(t.note, 'Tisch 5 ist jetzt Tisch 8');
    expect(t.orderName, 'Tisch 8');
    expect(t.number, isNull);
    expect(t.banner, isNull);
    expect(t.lines, isEmpty);
    expect(t.staffName, 'Kellner');
  });
}
