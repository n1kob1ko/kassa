// Lager (1.23.0): Waren, Bewegungen von Hand, Rezepte, "Zählt sich selbst",
// und das Abbuchen beim Bon und beim Storno.

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/stock_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/stock.dart';

import '../support/demo_fixtures.dart';
import '../support/sales.dart';

void main() {
  late TestShop shop;
  late StockRepository stock;

  setUp(() async {
    shop = await TestShop.open();
    stock = StockRepository(shop.db, shop.clock);
  });
  tearDown(() => shop.close());

  Future<int> milli(String id) => stock.milliOf(id);

  Future<int> moves() async =>
      (await shop.db
              .customSelect('SELECT COUNT(*) c FROM stock_moves')
              .getSingle())
          .read<int>('c');

  var sales = 0;
  Future<String> sell(Cart cart) async {
    final id = 'sale-${sales++}';
    await shop.receipts.finalizeCashSale(
      saleId: id,
      cart: cart,
      givenCents: 100000,
      staff: shop.anna,
    );
    return id;
  }

  group('Waren und Bewegungen von Hand', () {
    test(
      'anlegen: Bestand 0, am Ende der Liste, Name ohne Leerzeichen',
      () async {
        final a = await stock.createItem(
          name: ' Cola 0,5 ',
          unit: StockUnit.piece,
        );
        final b = await stock.createItem(name: 'Fleisch', unit: StockUnit.kg);
        final levels = await stock.levels();
        expect([for (final l in levels) l.item.id], [a, b]);
        expect(levels.first.item.name, 'Cola 0,5');
        expect(levels.first.milli, 0);
        expect(levels.last.item.unit, StockUnit.kg);
      },
    );

    test(
      'Lieferung, Weggeworfen, Gezählt; Rückgängig löscht die Bewegung',
      () async {
        final id = await stock.createItem(name: 'Cola', unit: StockUnit.piece);
        final d = await stock.book(
          id,
          StockMoveKind.delivery,
          24000,
          staff: shop.chef,
        );
        await stock.book(id, StockMoveKind.waste, 2000);
        expect(await milli(id), 22000);
        await stock.book(id, StockMoveKind.count, 20000);
        expect(await milli(id), 20000);
        expect(await stock.book(id, StockMoveKind.count, 20000), isNull);
        await stock.undoMove(d!);
        expect(await milli(id), -4000);
      },
    );

    test(
      'Gezählt bei Bestand unter 0: danach genau der gezählte Bestand',
      () async {
        final id = await stock.createItem(name: 'Brot', unit: StockUnit.piece);
        await stock.book(id, StockMoveKind.waste, 3000);
        expect(await milli(id), -3000);
        await stock.book(id, StockMoveKind.count, 10000);
        expect(await milli(id), 10000);
      },
    );

    test('Einheit ändern geht nur ohne Bewegung', () async {
      final id = await stock.createItem(name: 'Salat', unit: StockUnit.piece);
      await stock.setUnit(id, StockUnit.kg);
      expect((await stock.levels()).single.item.unit, StockUnit.kg);
      await stock.book(id, StockMoveKind.delivery, 2000);
      await expectLater(
        stock.setUnit(id, StockUnit.liter),
        throwsA(isA<StockUnitLockedException>()),
      );
      expect((await stock.levels()).single.item.unit, StockUnit.kg);
    });

    test('Grenzen: 0 und null heißen ohne', () async {
      final id = await stock.createItem(name: 'Cola', unit: StockUnit.piece);
      await stock.setLimits(
        id,
        minMilli: 24000,
        targetMilli: 48000,
        packMilli: 24000,
      );
      var item = (await stock.levels()).single.item;
      expect(
        (item.minMilli, item.targetMilli, item.packMilli),
        (24000, 48000, 24000),
      );
      await stock.setLimits(
        id,
        minMilli: 0,
        targetMilli: null,
        packMilli: 6000,
      );
      item = (await stock.levels()).single.item;
      expect(
        (item.minMilli, item.targetMilli, item.packMilli),
        (null, null, 6000),
      );
    });

    test('entfernen: nicht mehr in der Liste, Rezepte weg; zurückholen mit '
        'Rezepten', () async {
      final id = await stock.createItem(name: 'Cola', unit: StockUnit.piece);
      await stock.setRecipe(RecipeOwner.item, cola.id, id, 1000);
      final removed = await stock.archive(id);
      expect(removed, hasLength(1));
      expect(await stock.levels(), isEmpty);
      expect(await stock.watchRecipes().first, isEmpty);
      await stock.restore(id, recipes: removed);
      expect(await stock.levels(), hasLength(1));
      expect(await stock.watchRecipes().first, removed);
    });
  });

  group('Rezepte', () {
    test('setzen, ändern, mit 0 entfernen', () async {
      final id = await stock.createItem(name: 'Reis', unit: StockUnit.kg);
      await stock.setRecipe(RecipeOwner.option, reis.id, id, 150);
      await stock.setRecipe(RecipeOwner.option, reis.id, id, 180);
      expect(await stock.watchRecipes().first, [
        RecipeLine(
          owner: RecipeOwner.option,
          ownerId: reis.id,
          stockItemId: id,
          amountMilli: 180,
        ),
      ]);
      await stock.setRecipe(RecipeOwner.option, reis.id, id, 0);
      expect(await stock.watchRecipes().first, isEmpty);
    });

    test('Zählt sich selbst: Ware mit dem Namen in Stück, Rezept 1; Artikel '
        'mit Rezept bleiben', () async {
      final brot = await stock.createItem(name: 'Brot', unit: StockUnit.piece);
      await stock.setRecipe(RecipeOwner.item, teigtaschen.id, brot, 1000);
      final made = await stock.countSelf([
        (id: cola.id, name: 'Cola'),
        (id: teigtaschen.id, name: 'Teigtaschen'),
        (id: cola.id, name: 'Cola'),
      ]);
      expect(made.keys, [cola.id]);
      final levels = await stock.levels();
      expect([for (final l in levels) l.item.name], ['Brot', 'Cola']);
      expect(levels.last.item.unit, StockUnit.piece);
      expect(
        (await stock.watchRecipes().first)
            .where((r) => r.ownerId == cola.id)
            .single
            .amountMilli,
        1000,
      );
    });
  });

  group('Abbuchen beim Bon', () {
    test('Verkauf: Rezept mal Menge; Storno bucht genau das zurück, auch '
        'wenn das Rezept sich inzwischen geändert hat', () async {
      final c = await stock.createItem(name: 'Cola', unit: StockUnit.piece);
      await stock.setRecipe(RecipeOwner.item, cola.id, c, 1000);
      await stock.book(c, StockMoveKind.delivery, 24000);
      final sale = await sell(const Cart.empty().add(cola).add(cola));
      expect(await milli(c), 22000);
      await stock.setRecipe(RecipeOwner.item, cola.id, c, 2000);
      await shop.receipts.voidReceipt(sale, staff: shop.chef);
      expect(await milli(c), 24000);
    });

    test('Optionen zählen mit; gleiche Ware in Artikel und Option ergibt '
        'eine Bewegung mit der Summe', () async {
      final reisW = await stock.createItem(name: 'Reis', unit: StockUnit.kg);
      final huhn = await stock.createItem(name: 'Huhn', unit: StockUnit.kg);
      await stock.setRecipe(RecipeOwner.item, huhnBowl.id, huhn, 120);
      await stock.setRecipe(RecipeOwner.item, huhnBowl.id, reisW, 50);
      await stock.setRecipe(RecipeOwner.option, reis.id, reisW, 150);
      await stock.setRecipe(RecipeOwner.option, xxl.id, huhn, 60);
      final cart = const Cart.empty()
          .add(huhnBowl, options: [xxl, reis])
          .add(huhnBowl, options: [normal, nudeln]);
      await sell(cart);
      expect(await milli(huhn), -(180 + 120));
      expect(await milli(reisW), -(200 + 50));
      final rows = await shop.db
          .customSelect(
            "SELECT stock_item_id, delta_milli FROM stock_moves "
            "WHERE kind = 'sale' ORDER BY stock_item_id",
          )
          .get();
      expect(rows, hasLength(2));
    });

    test('ohne Rezept keine Bewegung; stillgelegte Ware bucht nicht', () async {
      await sell(const Cart.empty().add(cola));
      expect(await moves(), 0);
      final c = await stock.createItem(name: 'Cola', unit: StockUnit.piece);
      await stock.setRecipe(RecipeOwner.item, cola.id, c, 1000);
      await stock.archive(c);
      await sell(const Cart.empty().add(cola));
      expect(await moves(), 0);
    });

    test('Storno eines Bons ohne Bewegungen (vor dem Update): geht, keine '
        'Bewegung', () async {
      final sale = await sell(const Cart.empty().add(cola));
      final c = await stock.createItem(name: 'Cola', unit: StockUnit.piece);
      await stock.setRecipe(RecipeOwner.item, cola.id, c, 1000);
      await shop.receipts.voidReceipt(sale, staff: shop.chef);
      expect(await moves(), 0);
    });

    test('Pfand zurück bucht nichts zurück', () async {
      final c = await stock.createItem(name: 'Cola', unit: StockUnit.piece);
      await stock.setRecipe(RecipeOwner.item, cola.id, c, 1000);
      await sell(
        const Cart.empty()
            .add(cola)
            .setDepositReturn(depositCents: 25, quantity: 1),
      );
      expect(await milli(c), -1000);
    });
    test('fehlt die Tabelle des Lagers, entsteht der Bon trotzdem', () async {
      final c = await stock.createItem(name: 'Cola', unit: StockUnit.piece);
      await stock.setRecipe(RecipeOwner.item, cola.id, c, 1000);
      await shop.db.customStatement('DROP TABLE stock_moves');
      final before = await shop.db
          .customSelect('SELECT COUNT(*) c FROM receipts')
          .getSingle();
      final sale = await sell(const Cart.empty().add(cola));
      final after = await shop.db
          .customSelect('SELECT COUNT(*) c FROM receipts')
          .getSingle();
      expect(after.read<int>('c'), before.read<int>('c') + 1);
      await shop.receipts.voidReceipt(sale, staff: shop.chef);
    });
  });
}
