// Stufe 4b-1, Task 5: der Stand für das Handgerät und seine Änderungen
// (Spec 5.1, 5.5).

import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/domain/catalog.dart';
import 'package:kassa/domain/menu_dictionary.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/room.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/domain/table_access.dart';
import 'package:kassa/remote/mirror.dart';
import 'package:kassa/remote/mirror_wire.dart';

import 'mirror_samples.dart';

final _t0 = DateTime.utc(2026, 11, 30, 17);

RegisterMirror _mirror({
  int seq = 1,
  Catalog? catalog,
  List<Order>? orders,
}) {
  final c = catalog ?? sampleCatalog();
  return RegisterMirror(
    seq: seq,
    at: _t0.add(Duration(seconds: seq)),
    catalog: c,
    menuStamp: menuStampOf(c),
    dictionary: const MenuDictionary({
      'Schnitzel': {'en': 'Schnitzel', 'zh': '炸肉排', 'tr': 'Şnitzel'},
      'Bier': {'en': 'Beer', 'ar': 'بيرة'},
    }),
    staff: const [
      Staff(id: 'anna', name: 'Anna', role: StaffRole.staff),
      Staff(id: 'chef', name: 'Chef', role: StaffRole.chef),
    ],
    config: const MirrorConfig(
      tableCount: 20,
      rooms: [Room(key: 'lokal', first: 1, count: 12)],
      coursesEnabled: true,
      tableAccess: TableAccess.own,
      logoutAfterOrder: true,
      orderCancelChefOnly: true,
    ),
    soldOut: const {'suppe'},
    orders: orders ?? [sampleOrder()],
    missingSlips: const [
      MissingSlip(slipId: 'bon-1', orderId: 'tisch-7', station: 'kitchen'),
      MissingSlip(slipId: 'bon-2', orderId: 'tisch-7', station: 'bar'),
    ],
  );
}

RegisterMirror _roundTrip(RegisterMirror m) => RegisterMirror.fromJson(
  jsonDecode(jsonEncode(m.toJson())) as Map<String, dynamic>,
);

MirrorChange _changeRoundTrip(MirrorChange c) => MirrorChange.fromJson(
  jsonDecode(jsonEncode(c.toJson())) as Map<String, dynamic>,
);

Order _emptyOrder(String id, int table, {String owner = 'anna'}) => Order(
  id: id,
  kind: OrderKind.table,
  number: table,
  state: OrderState.open,
  openedAt: DateTime(2026, 11, 30, 18),
  openedById: owner,
  openedByName: owner,
  lines: const [],
);

void main() {
  test('im JSON eines Stands steht nirgends "pin", "draft" oder eine '
      'Kennung einer Zahlung', () {
    final text = jsonEncode(_mirror().toJson());
    expect(text, isNot(contains('"pin')));
    expect(text, isNot(contains('draft')));
    expect(text, isNot(contains('zahlung-77')));
    expect(text, isNot(contains('payment')));
    // Der Entwurf der Kassa (ein Bier) steht nicht als Zeile darin.
    final back = _roundTrip(_mirror());
    expect(back.orders.single.draft.isEmpty, isTrue);
    expect(back.orders.single.lockedByPaymentId, 'locked');
  });

  test('RegisterMirror toJson und fromJson; apply mit jedem Abschnitt '
      'einzeln; ordersPut ersetzt oder fügt an, ordersDrop entfernt; Lücke '
      'in seq wirft', () {
    final m = _mirror(seq: 5);
    final back = _roundTrip(m);
    expect(back, m);
    expect(back.seq, 5);
    expect(back.at, _t0.add(const Duration(seconds: 5)));
    expect(back.at.isUtc, isTrue);
    expect(back.menuStamp, m.menuStamp);
    expect(back.dictionary.entries, m.dictionary.entries);
    expect([for (final s in back.staff) (s.id, s.name, s.role)], [
      for (final s in m.staff) (s.id, s.name, s.role),
    ]);
    expect(back.config, m.config);
    expect(back.soldOut, {'suppe'});
    expect(back.missingSlips, m.missingSlips);
    expect(back.orders.single.openCents, m.orders.single.openCents);

    // Leere Abschnitte und Vorgaben fallen weg und kommen beim Lesen wieder.
    final empty = RegisterMirror(
      seq: 1,
      at: _t0,
      catalog: sampleCatalog(),
      menuStamp: menuStampOf(sampleCatalog()),
      dictionary: MenuDictionary.empty,
      staff: const [],
      config: const MirrorConfig(),
      soldOut: const {},
      orders: const [],
      missingSlips: const [],
    );
    final json = empty.toJson();
    expect(json.keys.toSet(), {'seq', 'at', 'menu'});
    expect(_roundTrip(empty), empty);
    expect(_roundTrip(empty).config.tableCount, tableCountDefault);

    MirrorChange change({
      Catalog? catalog,
      MenuDictionary? dictionary,
      List<Staff>? staff,
      MirrorConfig? config,
      Set<String>? soldOut,
      List<MissingSlip>? missingSlips,
      List<Order>? ordersPut,
      List<String>? ordersDrop,
    }) => _changeRoundTrip(
      MirrorChange(
        seq: 6,
        at: _t0.add(const Duration(minutes: 1)),
        catalog: catalog,
        menuStamp: catalog == null ? null : menuStampOf(catalog),
        dictionary: dictionary,
        staff: staff,
        config: config,
        soldOut: soldOut,
        missingSlips: missingSlips,
        ordersPut: ordersPut,
        ordersDrop: ordersDrop,
      ),
    );

    final cheaper = withItems(
      sampleCatalog(),
      (i) => i.id == 'bier' ? i.copyWith(priceCents: 400) : i,
    );
    var next = m.apply(change(catalog: cheaper));
    expect(next.seq, 6);
    expect(next.at, _t0.add(const Duration(minutes: 1)));
    expect(next.catalog.item('bier').priceCents, 400);
    expect(next.menuStamp, menuStampOf(cheaper));
    expect(next.soldOut, m.soldOut);

    next = m.apply(
      change(
        dictionary: const MenuDictionary({
          'Suppe': {'en': 'Soup'},
        }),
      ),
    );
    expect(next.dictionary.entries, {
      'Suppe': {'en': 'Soup'},
    });
    expect(next.menuStamp, m.menuStamp);

    next = m.apply(
      change(staff: const [Staff(id: 'b', name: 'Ben', role: StaffRole.staff)]),
    );
    expect([for (final s in next.staff) s.name], ['Ben']);

    next = m.apply(change(config: const MirrorConfig(tableCount: 30)));
    expect(next.config, const MirrorConfig(tableCount: 30));
    expect(next.config.tableAccess, TableAccess.all);

    next = m.apply(change(soldOut: const {}));
    expect(next.soldOut, isEmpty);

    next = m.apply(change(missingSlips: const []));
    expect(next.missingSlips, isEmpty);
    expect(next.orders.length, 1);

    // ordersPut ersetzt …
    final moved = orderFromWire({...orderToWire(sampleOrder()), 'n': 9});
    next = m.apply(change(ordersPut: [moved]));
    expect([for (final o in next.orders) (o.id, o.number)], [('tisch-7', 9)]);
    // … oder fügt an.
    next = m.apply(change(ordersPut: [_emptyOrder('neu', 3)]));
    expect({for (final o in next.orders) o.id}, {'tisch-7', 'neu'});
    // ordersDrop entfernt; eine unbekannte Kennung stört nicht.
    next = m.apply(change(ordersDrop: ['tisch-7', 'gibt-es-nicht']));
    expect(next.orders, isEmpty);

    // Lücke in seq wirft, auch eine alte Nummer.
    for (final seq in [5, 7, 1]) {
      final c = MirrorChange(seq: seq, at: _t0, soldOut: const {});
      expect(
        () => m.apply(c),
        throwsA(
          isA<MirrorGapException>()
              .having((e) => e.expected, 'expected', 6)
              .having((e) => e.got, 'got', seq),
        ),
      );
    }
  });

  test('eine Änderung schreibt nur ihre Abschnitte; ein leerer Abschnitt '
      'steht trotzdem darin', () {
    final c = MirrorChange(seq: 2, at: _t0, soldOut: const {});
    expect(c.toJson().keys.toSet(), {'seq', 'at', 'soldOut'});
    expect(_changeRoundTrip(c), c);
    expect(_changeRoundTrip(c).soldOut, isEmpty);
    expect(_changeRoundTrip(c).catalog, isNull);
    expect(_changeRoundTrip(c).ordersPut, isNull);
    final all = diffMirror(
      RegisterMirror(
        seq: 1,
        at: _t0,
        catalog: const Catalog(
          business: BusinessInfo(name: 'Leer'),
          categories: [],
          items: [],
          templates: [],
        ),
        menuStamp: 'x',
        dictionary: MenuDictionary.empty,
        staff: const [],
        config: const MirrorConfig(),
        soldOut: const {},
        orders: const [],
        missingSlips: const [],
      ),
      _mirror(seq: 2),
    )!;
    expect(_changeRoundTrip(all), all);
    expect(all.toJson().keys.toSet(), {
      'seq',
      'at',
      'menu',
      'dict',
      'staff',
      'config',
      'soldOut',
      'slips',
      'put',
    });
  });

  test('diffMirror: nichts geändert ist null; from.apply(diffMirror(from, '
      'to)) ist gleich to (zwanzig Paare aus einem Zufallsabend)', () {
    final m = _mirror(seq: 3);
    expect(diffMirror(m, _mirror(seq: 4)), isNull);
    expect(diffMirror(m, _roundTrip(m)), isNull);

    final evening = _RandomEvening(Random(4711));
    var from = evening.start();
    final kinds = <String>{};
    for (var pair = 0; pair < 20; pair++) {
      final to = evening.next(from);
      final change = diffMirror(from, to);
      expect(change, isNotNull, reason: 'Paar $pair');
      expect(change!.seq, from.seq + 1);
      kinds.addAll(change.toJson().keys);
      final applied = from.apply(_changeRoundTrip(change));
      expect(applied, to, reason: 'Paar $pair');
      // Ein Abschnitt, der gleich blieb, steht nicht in der Änderung.
      if (from.menuStamp == to.menuStamp) expect(change.catalog, isNull);
      if (from.soldOut.length == to.soldOut.length &&
          from.soldOut.containsAll(to.soldOut)) {
        expect(change.soldOut, isNull);
      }
      from = applied;
    }
    // Der Abend hat jeden Abschnitt mindestens einmal geändert.
    expect(kinds, containsAll(<String>[
      'menu',
      'dict',
      'staff',
      'config',
      'soldOut',
      'slips',
      'put',
      'drop',
    ]));
  });
}

/// Ein Abend mit zufälligen Änderungen: jeder Schritt ändert ein bis drei
/// Abschnitte, der erste reihum.
class _RandomEvening {
  _RandomEvening(this.rng);

  final Random rng;
  var _ids = 0;

  RegisterMirror start() => _mirror(seq: 1);

  RegisterMirror next(RegisterMirror m) {
    var catalog = m.catalog;
    var dictionary = m.dictionary;
    var staff = m.staff;
    var config = m.config;
    var soldOut = m.soldOut;
    var orders = m.orders;
    var slips = m.missingSlips;
    final steps = 1 + rng.nextInt(3);
    for (var s = 0; s < steps; s++) {
      // Der erste Schritt geht reihum, so kommt jeder Abschnitt dran.
      switch (s == 0 ? m.seq % 8 : rng.nextInt(8)) {
        case 0:
          final price = 100 + rng.nextInt(2000);
          catalog = withItems(
            catalog,
            (i) => i.id == 'suppe' ? i.copyWith(priceCents: price) : i,
          );
        case 1:
          dictionary = MenuDictionary({
            ...dictionary.entries,
            'Suppe': {'en': 'Soup ${rng.nextInt(100)}'},
          });
        case 2:
          staff = [
            ...staff,
            Staff(id: 's${_ids++}', name: 'Neu', role: StaffRole.staff),
          ];
        case 3:
          config = MirrorConfig(
            tableCount: 1 + rng.nextInt(99),
            tableAccess: TableAccess.values[rng.nextInt(2)],
            coursesEnabled: rng.nextBool(),
          );
        case 4:
          soldOut = soldOut.contains('bier')
              ? ({...soldOut}..remove('bier'))
              : {...soldOut, 'bier'};
        case 5:
          slips = [
            ...slips,
            MissingSlip(slipId: 'bon-${_ids++}', orderId: 'tisch-7'),
          ];
        case 6:
          orders = [
            ...orders,
            _emptyOrder('o${_ids++}', 1 + rng.nextInt(99), owner: 'chef'),
          ];
        default:
          if (orders.isEmpty) {
            orders = [sampleOrder()];
          } else if (rng.nextBool()) {
            orders = [...orders]..removeAt(rng.nextInt(orders.length));
          } else {
            final i = rng.nextInt(orders.length);
            final o = orders[i];
            orders = [...orders]
              ..[i] = orderFromWire({
                ...orderToWire(o),
                'n': 1 + rng.nextInt(99),
              });
          }
      }
    }
    final candidate = RegisterMirror(
      seq: m.seq + 1,
      at: m.at.add(Duration(seconds: 1 + rng.nextInt(600))),
      catalog: catalog,
      menuStamp: menuStampOf(catalog),
      dictionary: dictionary,
      staff: staff,
      config: config,
      soldOut: soldOut,
      orders: orders,
      missingSlips: slips,
    );
    // Ein Schritt, der zufällig nichts geändert hat, zählt nicht.
    return diffMirror(m, candidate) == null ? next(m) : candidate;
  }
}
