import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';

import '../support/demo_fixtures.dart';

void main() {
  test('add Cola, nextCourse(1), add Cola: zwei Zeilen, Gänge 0 und 2', () {
    final c = const Cart.empty().add(cola).nextCourse(1).add(cola);
    expect(c.lines.map((l) => (l.item.id, l.quantity, l.course)), [
      ('cola', 1, 0),
      ('cola', 1, 2),
    ]);
    expect(c.course, 2);
    expect(c.add(cola).lines.map((l) => (l.quantity, l.course)), [
      (1, 0),
      (2, 2),
    ]);
  });

  test(
    'freier Betrag kommt in den Gang der Trennlinie, Pfand zurück nicht',
    () {
      final c = const Cart.empty()
          .add(cola)
          .nextCourse(1)
          .addOpenAmount(amountCents: 500, rate: openAmountRates.first);
      expect(c.lines.last.course, 2);
      final returned = c.setDepositReturn(depositCents: 25, quantity: 1);
      expect(returned.lines.last.isDepositReturn, isTrue);
      expect(returned.lines.last.course, 0);
    },
  );

  test('nextCourse ist gesperrt, solange nach der letzten Trennlinie nichts '
      'liegt; am Anfang geht sie', () {
    const empty = Cart.empty();
    expect(empty.canNextCourse(1), isTrue);
    final c = empty.nextCourse(1);
    expect(c.course, 2);
    expect(c.canNextCourse(1), isFalse);
    expect(identical(c.nextCourse(1), c), isTrue);
    expect(c.add(cola).canNextCourse(1), isTrue);
    expect(c.add(cola).nextCourse(1).course, 3);
  });

  test('abgerufen ist 2: die erste Trennlinie ist der 3. Gang', () {
    final c = const Cart.empty().add(cola).nextCourse(2);
    expect(c.course, 3);
    expect(c.add(cola).lines.last.course, 3);
  });

  test('nach dem 9. Gang ist Schluss: canNextCourse false, nextCourse '
      'unverändert', () {
    var c = const Cart.empty().add(cola);
    for (var g = 2; g <= maxCourse; g++) {
      expect(c.canNextCourse(1), isTrue);
      c = c.nextCourse(1).add(cola);
      expect(c.course, g);
    }
    expect(c.canNextCourse(1), isFalse);
    expect(identical(c.nextCourse(1), c), isTrue);
    expect(const Cart.empty().canNextCourse(9), isFalse);
  });

  test('letzte Zeile nach der Trennlinie entfernt: Trennlinie weg (course 0 '
      'oder der vorige Gang mit Zeilen)', () {
    final one = const Cart.empty().add(cola).nextCourse(1).add(teigtaschen);
    expect(one.remove(one.lines.last.lineId).course, 0);
    expect(one.setQuantity(one.lines.last.lineId, 0).course, 0);
    final two = one.nextCourse(1).add(cola);
    expect(two.course, 3);
    final back = two.remove(two.lines.last.lineId);
    expect(back.course, 2);
    // Eine Zeile bleibt in dem Gang: die Trennlinie bleibt.
    final both = one.add(cola);
    expect(both.setQuantity(both.lines.last.lineId, 0).course, 2);
    // Eine andere Zeile entfernen lässt eine offene Trennlinie stehen.
    final open = const Cart.empty().add(cola).nextCourse(1);
    expect(open.remove(open.lines.first.lineId).course, 0);
    final openTwo = const Cart.empty().add(cola).add(teigtaschen).nextCourse(1);
    expect(openTwo.remove(openTwo.lines.first.lineId).course, 2);
  });

  test(
    'courseDividers: Gänge mit Zeilen, dazu die offene letzte Trennlinie',
    () {
      expect(const Cart.empty().add(cola).courseDividers, isEmpty);
      final c = const Cart.empty().add(cola).nextCourse(1).add(cola);
      expect(c.courseDividers, [2]);
      expect(c.nextCourse(1).courseDividers, [2, 3]);
    },
  );

  /// So steht ein Entwurf in 1.13.0 (`jsonEncode`); die Zeilenkennungen
  /// sind zufällig.
  test('toJson ohne Gänge ist Byte für Byte wie in 1.13.0 (Vorlage aus '
      'cart_test)', () {
    final c = const Cart.empty()
        .add(cola, lineId: 'L0')
        .add(cola)
        .add(huhnBowl, lineId: 'L1');
    expect(c.lines, hasLength(2));
    final withBowl = const Cart.empty().add(cola, lineId: 'L0').add(cola);
    expect(
      jsonEncode(withBowl.toJson()),
      '{"lines":[{"lineId":"L0","itemId":"cola","quantity":2,'
      '"optionIds":[]}]}',
    );
    final json = c.toJson();
    expect(json, isNot(contains('course')));
    for (final l in json['lines'] as List) {
      expect(l, isNot(contains('course')));
    }
  });

  test('toJson/fromJson mit Gängen und offener letzter Trennlinie: gleich '
      'nach hin und zurück', () {
    final c = const Cart.empty()
        .add(cola, lineId: 'a')
        .nextCourse(1)
        .add(teigtaschen, lineId: 'b')
        .nextCourse(1);
    expect(c.course, 3);
    final json = jsonDecode(jsonEncode(c.toJson())) as Map<String, dynamic>;
    expect(json['course'], 3);
    expect((json['lines'] as List)[0], isNot(contains('course')));
    expect((json['lines'] as List)[1]['course'], 2);
    for (final back in [Cart.fromJson(json, catalog), c.rebind(catalog)]) {
      expect(back.course, 3);
      expect(back.lines.map((l) => (l.lineId, l.course)), [('a', 0), ('b', 2)]);
      expect(jsonEncode(back.toJson()), jsonEncode(c.toJson()));
    }
  });

  test('fromJson mit course 12 oder "x": 9 und 0, wirft nicht', () {
    final back = Cart.fromJson({
      'course': 'x',
      'lines': [
        {
          'lineId': 'a',
          'itemId': 'cola',
          'quantity': 1,
          'optionIds': <String>[],
          'course': 12,
        },
        {
          'lineId': 'b',
          'itemId': 'cola',
          'quantity': 1,
          'optionIds': <String>[],
          'course': 'x',
        },
        {
          'lineId': 'c',
          'itemId': 'cola',
          'quantity': 1,
          'optionIds': <String>[],
          'course': -4,
        },
      ],
    }, catalog);
    expect(back.lines.map((l) => l.course), [9, 0, 0]);
    expect(back.course, 9);
    expect(
      Cart.fromJson({'lines': [], 'course': 'x'}, catalog).isEmpty,
      isTrue,
    );
  });

  test('Sonderzeilen und eingefrorene Zeilen haben immer Gang 0', () {
    final c = const Cart.empty()
        .add(cola)
        .nextCourse(1)
        .setDepositReturn(depositCents: 25, quantity: 1)
        .addVoucherSale(valueCents: 1000);
    expect(c.lines.skip(1).map((l) => l.course), [0, 0]);
    final json = c.toJson();
    for (final l in (json['lines'] as List).skip(1)) {
      (l as Map)['course'] = 5;
    }
    final back = Cart.fromJson(json, catalog);
    expect(back.lines.skip(1).map((l) => l.course), [0, 0]);
  });

  test('ein Bon ohne Zeile hat immer Gang 0, auf jedem Weg dorthin', () {
    final open = const Cart.empty().add(cola).nextCourse(1);
    expect(open.course, 2);
    // Menge 0, entfernen: die letzte Zeile geht, die Trennlinie mit.
    for (final c in [
      open.setQuantity(open.lines.single.lineId, 0),
      open.remove(open.lines.single.lineId),
    ]) {
      expect(c.isEmpty, isTrue);
      expect(c.course, 0);
      expect(c.courseDividers, isEmpty);
    }
    // Auch die Zeile "Pfand zurück" mit Menge 0 und eine Zeile in einem Gang.
    final deposit = const Cart.empty()
        .setDepositReturn(depositCents: 25, quantity: 1)
        .nextCourse(1);
    final gone = deposit.setDepositReturn(depositCents: 25, quantity: 0);
    expect(gone.isEmpty, isTrue);
    expect(gone.course, 0);
    final inCourse = const Cart.empty().nextCourse(1).add(cola);
    final none = inCourse.setQuantity(inCourse.lines.single.lineId, 0);
    expect(none.isEmpty, isTrue);
    expect(none.course, 0);
    expect(none.canNextCourse(1), isTrue);
  });

  test('removeOpenCourse nimmt nur die offene letzte Trennlinie weg', () {
    final open = const Cart.empty().add(cola).nextCourse(1);
    expect(open.course, 2);
    expect(open.removeOpenCourse().course, 0);
    expect(open.removeOpenCourse().lines, open.lines);
    // Der vorige Gang mit Zeilen bleibt.
    final three = open.add(teigtaschen).nextCourse(1);
    expect(three.course, 3);
    final back = three.removeOpenCourse();
    expect(back.course, 2);
    expect(back.courseDividers, [2]);
    // Liegt nach der letzten Trennlinie etwas, bleibt alles, wie es ist.
    final filled = open.add(teigtaschen);
    expect(identical(filled.removeOpenCourse(), filled), isTrue);
    expect(
      identical(const Cart.empty().removeOpenCourse(), const Cart.empty()),
      isTrue,
    );
    // Ohne Zeile am Anfang: die Trennlinie geht, nichts bleibt.
    expect(const Cart.empty().nextCourse(1).removeOpenCourse().course, 0);
  });
}
