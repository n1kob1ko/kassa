// Das Ziel des offenen Bons (Task 9): der Sofort-Bon von heute, der Entwurf
// einer Bestellung oder die Zahl-Ansicht einer Bestellung. Der Sofort-Bon in
// der Datenbank wird nur im Ziel "Sofort" angefasst.

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart' show RegisterKind;
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/catalog.dart' show TaxRate;
import 'package:kassa/domain/discount.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/kassa/cart_controller.dart';
import 'package:kassa/features/login/session.dart';

import '../support/demo_fixtures.dart';
import '../support/orders.dart';
import '../support/sales.dart';

void main() {
  late TestShop shop;
  late ProviderContainer container;
  late OrderRepository orders;

  setUp(() async {
    shop = await TestShop.open();
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(shop.db),
        clockProvider.overrideWithValue(shop.clock),
      ],
    );
    // Der Bon hört auf die Speisekarte, solange jemand ihn liest.
    container.listen(cartProvider, (_, _) {});
    expect(await container.read(sessionProvider.notifier).login('1111'), true);
    orders = container.read(orderRepositoryProvider);
    // Ein anderes Ziel als "Sofort" gibt es nur im Restaurant.
    final settings = container.read(settingsRepositoryProvider);
    await settings.save(
      (await settings.current()).copyWith(
        registerKind: RegisterKind.restaurant,
      ),
    );
  });
  tearDown(() async {
    container.dispose();
    await shop.close();
  });

  /// Stellt die Art der Kassa um und lässt den Bon darauf hören.
  Future<void> setKind(RegisterKind kind) async {
    final settings = container.read(settingsRepositoryProvider);
    await settings.save(
      (await settings.current()).copyWith(registerKind: kind),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }

  CartController register() => container.read(cartProvider.notifier);
  Cart state() => container.read(cartProvider);
  Future<String?> instantDraft() =>
      container.read(settingsRepositoryProvider).readDraft();

  /// Wartet, bis [done] stimmt (die Datenbank schreibt, ohne dass jemand
  /// wartet).
  Future<void> until(Future<bool> Function() done) async {
    for (var i = 0; i < 200; i++) {
      if (await done()) return;
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    fail('Es kam nicht an');
  }

  /// Ein paar Runden der Ereignisschleife, damit ein Schreiben, das es
  /// fälschlich gäbe, auch ankäme.
  Future<void> settle() async {
    for (var i = 0; i < 10; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  /// Legt Cola auf den Sofort-Bon und wartet auf den Entwurf.
  Future<String> colaOnRegister() async {
    // Der Entwurf vom Start ist gelesen (es gibt keinen).
    await settle();
    register().add(cola);
    await until(() async => await instantDraft() != null);
    return (await instantDraft())!;
  }

  test('editOrder: add schreibt den Entwurf der Bestellung, der Sofort-Bon '
      'in der Datenbank bleibt', () async {
    final before = await colaOnRegister();
    register().editOrder(
      orderId: 'tisch-3',
      kind: OrderKind.table,
      number: 3,
      draft: const Cart.empty(),
    );
    expect(
      container.read(cartTargetProvider),
      isA<OrderDraftTarget>()
          .having((t) => t.orderId, 'orderId', 'tisch-3')
          .having((t) => t.kind, 'kind', OrderKind.table)
          .having((t) => t.number, 'number', 3),
    );
    expect(state().isEmpty, isTrue);

    register().add(teigtaschen);
    register().add(teigtaschen);
    await until(() async => (await orders.find('tisch-3')) != null);
    await settle();
    final order = (await orders.find('tisch-3'))!;
    expect(order.kind, OrderKind.table);
    expect(order.number, 3);
    expect(order.openedByName, 'Anna');
    expect(
      [for (final l in order.draft.lines) (l.item.id, l.quantity)],
      [('teigtaschen', 2)],
    );
    expect(await instantDraft(), before);

    // Ein leerer Entwurf an einer Bestellung ohne Zeilen löscht sie: der
    // Tisch bleibt frei.
    register().clear();
    await until(() async => (await orders.find('tisch-3')) == null);
    expect(await instantDraft(), before);
  });

  test('backToInstant: der Sofort-Bon von vorher steht wieder da; Preis '
      'inzwischen geändert: neuer Preis', () async {
    await colaOnRegister();
    final oldPrice = cola.priceCents;
    register().editOrder(
      orderId: 'tisch-3',
      kind: OrderKind.table,
      number: 3,
      draft: const Cart.empty(),
    );
    register().add(teigtaschen);
    await shop.catalogRepo.updateItem('cola', priceCents: oldPrice + 50);
    await until(() async => (await orders.find('tisch-3')) != null);

    await register().backToInstant();
    expect(container.read(cartTargetProvider), isA<InstantTarget>());
    expect([for (final l in state().lines) l.item.id], ['cola']);
    expect(state().lines.single.item.priceCents, oldPrice + 50);
    // Der Entwurf der Bestellung bleibt an der Bestellung.
    expect(
      [for (final l in (await orders.find('tisch-3'))!.draft.lines) l.item.id],
      ['teigtaschen'],
    );

    // Ab jetzt schreibt der Bon wieder den Sofort-Bon.
    register().add(cola);
    await until(() async {
      final raw = await instantDraft();
      return raw != null && raw.contains('"quantity":2');
    });
  });

  test('payOrder: add, remove, setQuantity und clear schreiben nichts; '
      'Rabatt und Gutschein gehen', () async {
    final before = await colaOnRegister();
    final order = await tisch5(orders);
    final bill = billOf(order);
    register().payOrder(bill);
    expect(
      container.read(cartTargetProvider),
      isA<OrderPaymentTarget>().having((t) => t.orderId, 'orderId', tisch5Id),
    );
    expect(identical(state(), bill), isTrue);

    final lineId = bill.lines.first.lineId;
    register().add(teigtaschen);
    register().addOpenAmount(amountCents: 500, rate: TaxRate.reduced1);
    register().addVoucherSale(valueCents: 2000);
    register().setQuantity(lineId, 5);
    register().remove(lineId);
    register().setDepositReturns({25: 1});
    expect(identical(state(), bill), isTrue);

    const tenPercent = Discount.percent(10, DiscountReason.regular);
    register().setLineDiscount(lineId, tenPercent);
    expect(state().lines.first.discount, tenPercent);
    register().setReceiptDiscount(tenPercent);
    expect(state().discount, tenPercent);
    register().applyVoucher(
      const AppliedVoucher(
        voucherId: 'v1',
        code: '12345678',
        balanceCents: 500,
      ),
    );
    expect([for (final v in state().vouchers) v.voucherId], ['v1']);
    expect(state().order?.orderId, tisch5Id);

    register().clear();
    expect(state().isEmpty, isTrue);
    await settle();
    expect(await instantDraft(), before);
    final after = (await orders.find(tisch5Id))!;
    expect(after.draft.isEmpty, isTrue);
    expect(
      [for (final l in after.lines) l.openQuantity],
      [for (final l in order.lines) l.openQuantity],
    );

    expect(
      () => register().payOrder(const Cart.empty().add(cola)),
      throwsArgumentError,
    );
  });

  test('OrderDraftTarget nimmt keine Gutschein-Zeile und kein Pfand zurück '
      'an', () async {
    await settle();
    register().editOrder(
      orderId: 'tisch-4',
      kind: OrderKind.table,
      number: 4,
      draft: const Cart.empty().add(cola),
    );
    final draft = state();
    register().addVoucherSale(valueCents: 2000);
    register().setDepositReturns({25: 2});
    expect(identical(state(), draft), isTrue);
    expect(state().lines.any((l) => l.isVoucherSale), isFalse);
    expect(state().lines.any((l) => l.isDepositReturn), isFalse);
  });

  test('Imbiss (nie ein anderes Ziel): der Entwurf wird geschrieben und '
      'gelesen wie in 1.12.0', () async {
    await setKind(RegisterKind.imbiss);
    expect(container.read(cartTargetProvider), isA<InstantTarget>());
    await colaOnRegister();
    register().add(teigtaschen);
    await until(() async {
      final raw = await instantDraft();
      return raw != null && raw.contains('teigtaschen');
    });
    final raw = (await instantDraft())!;
    expect(raw, jsonEncode(state().toJson()));
    // backToInstant ändert im Ziel "Sofort" nichts.
    final now = state();
    await register().backToInstant();
    expect(identical(state(), now), isTrue);

    // Ein neuer Start liest ihn.
    final again = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(shop.db),
        clockProvider.overrideWithValue(shop.clock),
      ],
    );
    addTearDown(again.dispose);
    again.listen(cartProvider, (_, _) {});
    for (var i = 0; i < 200 && again.read(cartProvider).isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(jsonEncode(again.read(cartProvider).toJson()), raw);

    register().clear();
    await until(() async => await instantDraft() == null);
  });

  test('Bestellung offen, Art auf Imbiss: das Ziel ist wieder "Sofort", '
      'Cola schreibt den Sofort-Bon, keine Bestellung entsteht', () async {
    final before = await colaOnRegister();
    register().editOrder(
      orderId: 'tisch-3',
      kind: OrderKind.table,
      number: 3,
      draft: const Cart.empty(),
    );
    await setKind(RegisterKind.imbiss);
    await until(
      () async => container.read(cartTargetProvider) is InstantTarget,
    );
    expect(jsonEncode(state().toJson()), before);

    register().add(cola);
    await until(() async {
      final raw = await instantDraft();
      return raw != null && raw.contains('"quantity":2');
    });
    await settle();
    expect(await orders.find('tisch-3'), isNull);
    expect(await orders.openCount(), 0);
  });

  test('Zahl-Ansicht offen, Art auf Imbiss: die Kassa ist nicht '
      'eingefroren', () async {
    final before = await colaOnRegister();
    final order = await tisch5(orders);
    register().payOrder(billOf(order));
    await setKind(RegisterKind.imbiss);
    await until(
      () async => container.read(cartTargetProvider) is InstantTarget,
    );
    expect(jsonEncode(state().toJson()), before);
    expect(state().order, isNull);

    register().add(teigtaschen);
    expect([for (final l in state().lines) l.item.id], ['cola', 'teigtaschen']);
    await until(() async {
      final raw = await instantDraft();
      return raw != null && raw.contains('teigtaschen');
    });
    // Die Bestellung bleibt, wie sie war.
    final after = (await orders.find(tisch5Id))!;
    expect(after.draft.isEmpty, isTrue);
    expect(after.lockedByPaymentId, isNull);
  });

  test('Im Imbiss bleibt das Ziel "Sofort", auch wenn sich andere '
      'Einstellungen ändern', () async {
    await setKind(RegisterKind.imbiss);
    await colaOnRegister();
    expect(container.read(cartTargetProvider), isA<InstantTarget>());
    final settings = container.read(settingsRepositoryProvider);
    await settings.save((await settings.current()).copyWith(tableCount: 20));
    await settle();
    expect(container.read(cartTargetProvider), isA<InstantTarget>());
    expect([for (final l in state().lines) l.item.id], ['cola']);

    // editOrder und payOrder ändern im Imbiss nichts.
    final now = state();
    register().editOrder(
      orderId: 'tisch-3',
      kind: OrderKind.table,
      number: 3,
      draft: const Cart.empty(),
    );
    register().payOrder(billOf(await tisch5(orders)));
    expect(container.read(cartTargetProvider), isA<InstantTarget>());
    expect(identical(state(), now), isTrue);
  });
}
