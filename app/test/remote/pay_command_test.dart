// Stufe 4b-2a, Task 4: die Aufträge für Zahlung, Beleg und Abrechnung als
// Werte mit JSON, dazu die drei neuen Absagegründe und ihre Sätze.

import 'dart:convert';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/domain/cart.dart' show maxQuantity;
import 'package:kassa/features/handheld/handheld_commands.dart';
import 'package:kassa/l10n/generated/l10n.dart';
import 'package:kassa/remote/command.dart';

Map<String, dynamic> _pay() => {
  'kind': 'payCash',
  'orderId': 'o1',
  'units': [
    {'lineId': 'a', 'quantity': 2},
    {'lineId': 'b', 'quantity': 1},
  ],
  'givenCents': 2000,
  'expectDueCents': 1850,
  'receiptId': 'r1',
};

void main() {
  final fails = throwsA(isA<FormatException>());

  test('jeder neue Auftrag: toJson und fromJson ergeben denselben Wert', () {
    final all = <RemoteCommand>[
      const PayCash(
        orderId: 'o1',
        units: [PayUnit(lineId: 'a', quantity: 2)],
        givenCents: 2000,
        expectDueCents: 1850,
        receiptId: 'r1',
      ),
      const PrintReceipt(receiptId: 'r1'),
      const ReceiptShown(receiptId: 'r1'),
      const ReceiptReady(receiptId: 'r1'),
      const GetSettlement(),
      const PrintSettlement(),
    ];
    for (final c in all) {
      final json = jsonDecode(jsonEncode(c.toJson())) as Map<String, dynamic>;
      final back = RemoteCommand.fromJson(json);
      expect(back, c);
      expect(back.runtimeType, c.runtimeType);
      expect(back.toJson(), c.toJson());
    }
    expect(const PayCash(
      orderId: 'o1',
      units: [PayUnit(lineId: 'a', quantity: 2)],
      givenCents: 0,
      expectDueCents: 1,
      receiptId: 'r1',
    ).kind, 'payCash');
    expect(const GetSettlement().kind, 'settlement');
    expect(const PrintSettlement().kind, 'printSettlement');
  });

  test('PayCash.fromJson wirft bei leerer Liste, doppelter Zeile, Menge 0 und '
      '100, 201 Einträgen, givenCents -1 und 10000000, expectDueCents 0, '
      'leerer receiptId', () {
    expect(RemoteCommand.fromJson(_pay()), isA<PayCash>());
    expect(maxQuantity, 99);
    expect(() => RemoteCommand.fromJson(_pay()..['units'] = []), fails);
    expect(
      () => RemoteCommand.fromJson(
        _pay()
          ..['units'] = [
            {'lineId': 'a', 'quantity': 1},
            {'lineId': 'a', 'quantity': 1},
          ],
      ),
      fails,
    );
    for (final q in [0, 100, -1]) {
      expect(
        () => RemoteCommand.fromJson(
          _pay()
            ..['units'] = [
              {'lineId': 'a', 'quantity': q},
            ],
        ),
        fails,
      );
    }
    List<Map<String, dynamic>> many(int n) => [
      for (var i = 0; i < n; i++) {'lineId': 'l$i', 'quantity': 1},
    ];
    expect(RemoteCommand.fromJson(_pay()..['units'] = many(200)), isA<PayCash>());
    expect(() => RemoteCommand.fromJson(_pay()..['units'] = many(201)), fails);
    expect(RemoteCommand.fromJson(_pay()..['givenCents'] = 0), isA<PayCash>());
    expect(
      RemoteCommand.fromJson(_pay()..['givenCents'] = 9999999),
      isA<PayCash>(),
    );
    expect(() => RemoteCommand.fromJson(_pay()..['givenCents'] = -1), fails);
    expect(
      () => RemoteCommand.fromJson(_pay()..['givenCents'] = 10000000),
      fails,
    );
    expect(() => RemoteCommand.fromJson(_pay()..['expectDueCents'] = 0), fails);
    expect(
      RemoteCommand.fromJson(_pay()..['expectDueCents'] = 9999999),
      isA<PayCash>(),
    );
    expect(
      () => RemoteCommand.fromJson(_pay()..['expectDueCents'] = 10000000),
      fails,
    );
    expect(() => RemoteCommand.fromJson(_pay()..['receiptId'] = ''), fails);
    expect(() => RemoteCommand.fromJson(_pay()..['orderId'] = ''), fails);
    expect(() => RemoteCommand.fromJson(_pay()..remove('units')), fails);
    expect(() => RemoteCommand.fromJson(_pay()..['givenCents'] = '5'), fails);
    expect(
      () => RemoteCommand.fromJson({'kind': 'printReceipt', 'receiptId': ''}),
      fails,
    );
    expect(
      () => RemoteCommand.fromJson({'kind': 'receiptShown', 'receiptId': ''}),
      fails,
    );
    expect(
      () => RemoteCommand.fromJson({'kind': 'receiptReady', 'receiptId': ''}),
      fails,
    );
  });

  test('PayCash.fromJson liest nur seine Felder: ein mitgeschickter Preis '
      '(price, totalCents, discount) fällt weg', () {
    final json = _pay()
      ..['price'] = 1
      ..['totalCents'] = 1
      ..['discount'] = 50;
    (json['units'] as List).first['price'] = 1;
    final c = RemoteCommand.fromJson(json);
    final out = jsonEncode(c.toJson());
    expect(out, isNot(contains('price')));
    expect(out, isNot(contains('totalCents')));
    expect(out, isNot(contains('discount')));
    expect(c.toJson().keys.toSet(), {
      'kind',
      'orderId',
      'units',
      'givenCents',
      'expectDueCents',
      'receiptId',
    });
  });

  test('readOnly: wahr nur bei receiptReady und settlement', () {
    expect(const ReceiptReady(receiptId: 'r').readOnly, isTrue);
    expect(const GetSettlement().readOnly, isTrue);
    expect(const PrintReceipt(receiptId: 'r').readOnly, isFalse);
    expect(const ReceiptShown(receiptId: 'r').readOnly, isFalse);
    expect(const PrintSettlement().readOnly, isFalse);
    expect(const PrintSlip(slipId: 's').readOnly, isFalse);
    expect(const PrintInterim(orderId: 'o').readOnly, isFalse);
    expect(RemoteCommand.fromJson(_pay()).readOnly, isFalse);
  });

  test('Refusal: die drei neuen Namen stehen am Ende, die elf alten behalten '
      'Namen und Reihenfolge', () {
    expect(Refusal.values.map((r) => r.name).toList(), [
      'notYours',
      'locked',
      'closed',
      'menuChanged',
      'soldOut',
      'changed',
      'tableTaken',
      'notAllowed',
      'nothingToOrder',
      'noPrinter',
      'failed',
      'counting',
      'payAtRegister',
      'tooLittle',
    ]);
  });

  test('refusalText kennt jeden Wert von Refusal in fünf Sprachen (keiner '
      'ist leer)', () {
    for (final code in ['de', 'en', 'zh', 'tr', 'ar']) {
      final l = lookupL10n(Locale(code));
      for (final r in Refusal.values) {
        expect(
          refusalText(l, r, place: 'Tisch 5').trim(),
          isNotEmpty,
          reason: '$code $r',
        );
      }
    }
    final de = lookupL10n(const Locale('de'));
    expect(
      refusalText(de, Refusal.counting, place: 'x'),
      'Die Kassa macht gerade den Tagesabschluss. Bitte kurz warten.',
    );
    expect(
      refusalText(de, Refusal.payAtRegister, place: 'x'),
      'Bitte an der Kassa kassieren.',
    );
    expect(
      refusalText(de, Refusal.tooLittle, place: 'x'),
      'Gegeben ist weniger als der Betrag.',
    );
  });

  test('die drei neuen Absagegründe überstehen toJson und fromJson', () {
    for (final r in [
      Refusal.counting,
      Refusal.payAtRegister,
      Refusal.tooLittle,
    ]) {
      for (final data in [
        const <String, dynamic>{},
        const <String, dynamic>{'dueCents': 1850},
      ]) {
        final a = RemoteAnswer.refused(r, data);
        final back = RemoteAnswer.fromJson(
          jsonDecode(jsonEncode(a.toJson())) as Map<String, dynamic>,
        );
        expect(back.refusal, r);
        expect(back.ok, isFalse);
        expect(back.data, data);
        expect(back, a);
      }
    }
  });
}
