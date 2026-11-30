// Stufe 4b-1, Task 2: die Aufträge der Handgeräte und die Antworten der
// Kassa als Werte mit JSON.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/remote/command.dart';

void main() {
  final all = <RemoteCommand>[
    const PlaceRound(
      place: RemotePlace.table(5),
      lines: [
        RemoteLine(
          lineId: 'l1',
          itemId: 'cola',
          quantity: 2,
          optionIds: [],
          course: 0,
        ),
        RemoteLine(
          lineId: 'l2',
          itemId: 'huhn-bowl',
          quantity: 1,
          optionIds: ['a', 'b'],
          course: 2,
        ),
      ],
      menuStamp: 'stempel',
    ),
    const PlaceRound(
      place: RemotePlace.counterNew(),
      lines: [],
      menuStamp: 's',
    ),
    const PlaceRound(
      place: RemotePlace.order('o-1'),
      lines: [
        RemoteLine(
          lineId: 'x',
          itemId: 'cola',
          quantity: 99,
          optionIds: [],
          course: 9,
        ),
      ],
      menuStamp: 's',
    ),
    const CancelLine(
      orderId: 'o-1',
      lineId: 'l-1',
      quantity: 2,
      reason: CancelReason.guestDeclined,
    ),
    const CallCourse(orderId: 'o-1'),
    const MoveTable(orderId: 'o-1', table: 7),
    const HandOverOrder(orderId: 'o-1', toStaffId: 'ben'),
    const HandBackOrder(
      orderId: 'o-1',
      backStaffId: 'anna',
      backStaffName: 'Anna',
    ),
    const PrintInterim(orderId: 'o-1'),
    const PrintSlip(slipId: 'z-1'),
  ];

  test('jeder Auftrag: toJson und fromJson ergeben denselben Auftrag; '
      'unbekannte Art, fehlendes Feld, Menge 0 und 100 werfen '
      'FormatException', () {
    final kinds = <String>{};
    for (final c in all) {
      // Über Text, wie über die Leitung.
      final json =
          jsonDecode(jsonEncode(c.toJson())) as Map<String, dynamic>;
      expect(json['kind'], c.kind);
      kinds.add(c.kind);
      final back = RemoteCommand.fromJson(json);
      expect(back.runtimeType, c.runtimeType);
      expect(back.toJson(), c.toJson());
      expect(back, c);
    }
    expect(kinds, {
      'placeRound',
      'cancel',
      'callCourse',
      'move',
      'handOver',
      'handBack',
      'interim',
      'printSlip',
    });

    Map<String, dynamic> place() =>
        jsonDecode(jsonEncode(all.first.toJson())) as Map<String, dynamic>;
    Matcher fails = throwsA(isA<FormatException>());

    expect(() => RemoteCommand.fromJson({'kind': 'pay'}), fails);
    expect(() => RemoteCommand.fromJson({}), fails);
    expect(() => RemoteCommand.fromJson({'kind': 'callCourse'}), fails);
    expect(
      () => RemoteCommand.fromJson({'kind': 'callCourse', 'orderId': 5}),
      fails,
    );
    expect(
      () => RemoteCommand.fromJson({'kind': 'move', 'orderId': 'o'}),
      fails,
    );
    expect(
      () => RemoteCommand.fromJson({
        'kind': 'cancel',
        'orderId': 'o',
        'lineId': 'l',
        'quantity': 1,
        'reason': 'weil',
      }),
      fails,
    );
    expect(
      () => RemoteCommand.fromJson({
        'kind': 'cancel',
        'orderId': 'o',
        'lineId': 'l',
        'quantity': 0,
        'reason': 'wrong_entry',
      }),
      fails,
    );
    expect(() => RemoteCommand.fromJson(place()..remove('menuStamp')), fails);
    expect(() => RemoteCommand.fromJson(place()..remove('place')), fails);
    expect(
      () => RemoteCommand.fromJson(place()..['place'] = {'kind': 'garten'}),
      fails,
    );
    expect(
      () => RemoteCommand.fromJson(place()..['place'] = {'kind': 'table'}),
      fails,
    );
    for (final bad in [0, 100, -1, '2', 1.5, null]) {
      final json = place();
      (json['lines'] as List).first['quantity'] = bad;
      expect(() => RemoteCommand.fromJson(json), fails, reason: '$bad');
    }
    // Tische nur 1 bis 99, als Ort und als Ziel von "Tisch wechseln".
    for (final bad in [0, -3, 100, 1000000]) {
      expect(
        () => RemoteCommand.fromJson(place()..['place'] = {
          'kind': 'table',
          'number': bad,
        }),
        fails,
        reason: 'Ort $bad',
      );
      expect(
        () => RemoteCommand.fromJson({
          'kind': 'move',
          'orderId': 'o',
          'table': bad,
        }),
        fails,
        reason: 'Ziel $bad',
      );
    }
    for (final good in [1, 99]) {
      expect(
        RemoteCommand.fromJson(place()..['place'] = {
          'kind': 'table',
          'number': good,
        }),
        isA<PlaceRound>(),
      );
      expect(
        RemoteCommand.fromJson({'kind': 'move', 'orderId': 'o', 'table': good}),
        MoveTable(orderId: 'o', table: good),
      );
    }
    for (final bad in [-1, 10, '2']) {
      final json = place();
      (json['lines'] as List).first['course'] = bad;
      expect(() => RemoteCommand.fromJson(json), fails, reason: '$bad');
    }
    final noItem = place();
    (noItem['lines'] as List).first.remove('itemId');
    expect(() => RemoteCommand.fromJson(noItem), fails);
    final badOption = place();
    (badOption['lines'] as List).last['optionIds'] = [1];
    expect(() => RemoteCommand.fromJson(badOption), fails);
    expect(
      () => RemoteCommand.fromJson(place()..['lines'] = 'cola'),
      fails,
    );
  });

  test('Antworten: toJson und fromJson ergeben dieselbe Antwort', () {
    final answers = [
      const RemoteAnswer.ok(),
      const RemoteAnswer.ok({'orderId': 'o', 'round': 2}),
      for (final r in Refusal.values) RemoteAnswer.refused(r),
      const RemoteAnswer.refused(Refusal.notYours, {'ownerName': 'Anna'}),
    ];
    for (final a in answers) {
      final json =
          jsonDecode(jsonEncode(a.toJson())) as Map<String, dynamic>;
      final back = RemoteAnswer.fromJson(json);
      expect(back.ok, a.ok);
      expect(back.refusal, a.refusal);
      expect(back.data, a.data);
      expect(back, a);
    }
    expect(const RemoteAnswer.ok().ok, isTrue);
    expect(const RemoteAnswer.refused(Refusal.locked).ok, isFalse);
    expect(
      () => RemoteAnswer.fromJson({'ok': false, 'refusal': 'weil'}),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => RemoteAnswer.fromJson({'ok': 'ja'}),
      throwsA(isA<FormatException>()),
    );
  });
}
