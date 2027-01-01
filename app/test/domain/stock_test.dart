// Lager (1.23.0): Status, Menge zum Nachkaufen, Anzeige der Mengen, Eingabe.

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/domain/stock.dart';

StockLevel level(
  int milli, {
  StockUnit unit = StockUnit.piece,
  int? min,
  int? target,
  int? pack,
}) => StockLevel(
  item: StockItem(
    id: 'w',
    name: 'Ware',
    unit: unit,
    minMilli: min,
    targetMilli: target,
    packMilli: pack,
    position: 0,
  ),
  milli: milli,
);

void main() {
  group('Status und Nachkaufen', () {
    test('über dem Mindestbestand: gut, nicht auf der Liste', () {
      final l = level(30000, min: 24000, target: 48000);
      expect(l.status, StockStatus.ok);
      expect(l.onShoppingList, isFalse);
      expect(l.buyMilli, isNull);
    });

    test('gleich dem Mindestbestand: nachkaufen bis zum Ziel', () {
      final l = level(24000, min: 24000, target: 48000);
      expect(l.status, StockStatus.low);
      expect(l.buyMilli, 24000);
    });

    test('ohne Ziel: das Doppelte des Mindestbestands', () {
      expect(level(3000, min: 10000).buyMilli, 17000);
    });

    test('Gebinde 24, Bestand 5, Mindest 24, Ziel 48: 2 Kisten (48)', () {
      final l = level(5000, min: 24000, target: 48000, pack: 24000);
      expect(l.buyMilli, 48000);
      expect(l.packsToBuy, 2);
    });

    test('ohne Mindestbestand: erst bei 0 auf der Liste', () {
      expect(level(1000).onShoppingList, isFalse);
      expect(level(1000).status, StockStatus.ok);
      final empty = level(0);
      expect(empty.status, StockStatus.empty);
      expect(empty.onShoppingList, isTrue);
      expect(empty.buyMilli, isNull);
    });

    test('leer ohne Mindest und Ziel, mit Gebinde: ein Gebinde', () {
      final l = level(0, pack: 6000);
      expect(l.buyMilli, 6000);
      expect(l.packsToBuy, 1);
    });

    test('unter 0 ist leer; zu kaufen rechnet ab dem negativen Bestand', () {
      final l = level(-2000, min: 5000, target: 10000);
      expect(l.status, StockStatus.empty);
      expect(l.buyMilli, 12000);
    });

    test('Ziel kleiner als Bestand (falsch eingestellt): keine Menge', () {
      expect(level(8000, min: 10000, target: 5000).buyMilli, isNull);
      expect(level(8000, min: 10000, target: 5000, pack: 6000).buyMilli, 6000);
    });
  });

  group('Anzeige', () {
    StockAmountText t(int milli, StockUnit u) => stockAmountText(milli, u);

    test('Stück', () {
      expect(t(12000, StockUnit.piece).number, '12');
      expect(t(12000, StockUnit.piece).symbol, StockSymbol.piece);
      expect(t(500, StockUnit.piece).number, '0,5');
      expect(t(-3000, StockUnit.piece).number, '−3');
    });

    test('kg ab 1 kg in kg, darunter in g', () {
      expect(t(3250, StockUnit.kg).number, '3,25');
      expect(t(3250, StockUnit.kg).symbol, StockSymbol.kg);
      expect(t(1000, StockUnit.kg).number, '1');
      expect(t(120, StockUnit.kg).number, '120');
      expect(t(120, StockUnit.kg).symbol, StockSymbol.g);
      expect(t(0, StockUnit.kg).symbol, StockSymbol.g);
      expect(t(-250, StockUnit.kg).number, '−250');
    });

    test('Liter ab 1 l in l, darunter in ml', () {
      expect(t(1500, StockUnit.liter).number, '1,5');
      expect(t(1500, StockUnit.liter).symbol, StockSymbol.liter);
      expect(t(330, StockUnit.liter).number, '330');
      expect(t(330, StockUnit.liter).symbol, StockSymbol.ml);
    });

    test('große Zahlen mit Tausenderpunkt', () {
      expect(t(12500000, StockUnit.piece).number, '12.500');
    });
  });

  group('Eingabe', () {
    QuantityInput type(QuantityInput i, String keys) {
      for (final k in keys.split('')) {
        i = i.tap(k);
      }
      return i;
    }

    test('in der Einheit: Komma, bis drei Stellen', () {
      final i = type(const QuantityInput.inUnit(), '3,2505');
      expect(i.text, '3,250');
      expect(i.milli, 3250);
    });

    test('ganze Tausendstel (g, ml): kein Komma', () {
      final i = type(const QuantityInput.inThousandths(), '12,0');
      expect(i.text, '120');
      expect(i.milli, 120);
    });

    test('leer ist 0, Löschen, führende Null', () {
      var i = const QuantityInput.inUnit();
      expect(i.milli, 0);
      expect(i.isEmpty, isTrue);
      i = type(i, '05');
      expect(i.text, '5');
      i = i.tap('back');
      expect(i.isEmpty, isTrue);
      i = type(i, ',5');
      expect(i.text, '0,5');
      expect(i.milli, 500);
    });

    test('höchstens 6 Stellen vor dem Komma', () {
      expect(type(const QuantityInput.inUnit(), '12345678').text, '123456');
    });
  });
}
