// Die Zahl-Ansicht einer Bestellung (Task 13, Spec 5.6): links eine ruhige
// Fläche mit dem Namen und "Zurück", rechts der Bon von heute mit den
// eingefrorenen Zeilen. Nach "Bezahlt" heißt die Taste "Nächste Rechnung"
// (noch etwas offen, weiter zu "Getrennt") oder "Fertig" (zur Übersicht).

import 'dart:async';
import 'dart:convert';

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/devices/card_terminal.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/feature_access.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/kassa/cart_controller.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:material_ui/material_ui.dart';

import '../support/cash_pump.dart';
import '../support/demo_fixtures.dart';
import '../support/digital_pump.dart';
import '../support/fake_devices.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';
import '../support/signature_pump.dart';

Finder _key(String key) => find.byKey(Key(key));

/// Bestellungen wie in der Datenbank; mit [gate] wartet (oder scheitert)
/// jedes [find] zuerst an diesem.
class _GatedOrders extends OrderRepository {
  _GatedOrders(super.db, super.clock, super.days);

  Future<void> Function()? gate;

  @override
  Future<Order?> find(String orderId) async {
    final gate = this.gate;
    if (gate != null) await gate();
    return super.find(orderId);
  }
}

_GatedOrders _orders(WidgetTester t) =>
    containerOf(t).read(orderRepositoryProvider) as _GatedOrders;

/// Tippt [key], auch wenn nichts den Tipp annimmt.
Future<void> _tryTap(WidgetTester t, String key) async {
  if (_key(key).evaluate().isEmpty) return;
  await t.tap(_key(key), warnIfMissed: false);
  await t.pumpAndSettle();
}

Finder _in(Finder of, String text) =>
    find.descendant(of: of, matching: find.text(text));

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.pumpAndSettle();
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

/// Restaurant mit Tisch 5 aus [tisch5] (offen 24,70 €, 4 Stück), Drucker
/// eingerichtet, Küche am Bondrucker (falscher Dienst). [settings] ändert
/// die Einstellungen dazu.
Future<FakeKitchenService> _pump(
  WidgetTester t, {
  Size size = const Size(1280, 800),
  double textScale = 1.0,
  AppLanguage language = AppLanguage.de,
  RegisterSettings Function(RegisterSettings s)? settings,
  List<Override>? base,
  bool gated = false,
}) async {
  final kitchen = FakeKitchenService();
  await pumpKassa(
    t,
    size: size,
    textScale: textScale,
    overrides: [
      ...base ??
          await memoryOverrides(
            clock: FixedClock(DateTime(2026, 11, 17, 18, 42)),
          ),
      kitchenServiceProvider.overrideWithValue(kitchen),
      if (gated)
        orderRepositoryProvider.overrideWith(
          (ref) => _GatedOrders(
            ref.watch(databaseProvider),
            ref.watch(clockProvider),
            ref.watch(dayRepositoryProvider),
          ),
        ),
    ],
  );
  await setUpPrinter(t);
  await setSettings(t, (s) {
    final r = s.copyWith(
      registerKind: RegisterKind.restaurant,
      tableCount: 12,
      language: language,
      kitchenMode: KitchenMode.receiptPrinter,
    );
    return settings == null ? r : settings(r);
  });
  await tisch5(ordersOf(t), staff: await staffOf(t));
  await t.pumpAndSettle();
  return kitchen;
}

/// Tisch 5 öffnen, "Zahlen", "Alles": die Zahl-Ansicht.
Future<void> _payAll(WidgetTester t) async {
  await _tap(t, 'table-tile-5');
  await _tap(t, 'pay-order');
  await _tap(t, 'pay-all');
  expect(_key('order-pay-header'), findsOneWidget);
}

/// Tisch 5 öffnen, "Zahlen", "Getrennt", je Artikel in [items] ein Tipp
/// links, "Weiter".
Future<void> _paySplit(WidgetTester t, Order order, List<String> items) async {
  await _tap(t, 'table-tile-5');
  await _tap(t, 'pay-order');
  await _tap(t, 'pay-split');
  for (final i in items) {
    await _tap(t, 'split-table-${lineOfItem(order, i).id}');
  }
  await _tap(t, 'split-continue');
  expect(_key('order-pay-header'), findsOneWidget);
}

/// "Bar" und "Abschließen" mit dem passenden Betrag.
Future<void> _payCashExact(WidgetTester t) async {
  await _tap(t, 'pay-cash');
  await _tap(t, 'finish-sale');
}

Future<Order> _stored(WidgetTester t) async =>
    (await ordersOf(t).find(tisch5Id))!;

Future<int> _receipts(WidgetTester t) async => receiptCount(t);

/// Je Zeile von Tisch 5 (Artikel) wie viel offen und bezahlt ist.
Future<Map<String, (int, int)>> _units(WidgetTester t) async => {
  for (final l in (await _stored(t)).lines)
    l.snapshot.itemId: (l.openQuantity, l.paidQuantity),
};

/// Kein Fehler, kein Text ragt aus seinem Rahmen, keiner ist abgeschnitten
/// (Auslassungspunkte dürfen kürzen).
void _expectClean(WidgetTester t, String where) {
  final error = t.takeException();
  expect(error, isNull, reason: '$where: $error');
  for (final e in find.byType(RichText).evaluate()) {
    final box = e.renderObject;
    if (box is! RenderParagraph || !box.attached || !box.hasSize) continue;
    if (box.size.isEmpty) continue;
    final text = box.text.toPlainText();
    final parent = box.parent;
    if (parent is RenderBox && parent.hasSize) {
      final rect = MatrixUtils.transformRect(
        box.getTransformTo(null),
        Offset.zero & box.size,
      );
      final outer = MatrixUtils.transformRect(
        parent.getTransformTo(null),
        Offset.zero & parent.size,
      );
      expect(
        outer.inflate(0.5).contains(rect.topLeft) &&
            outer.inflate(0.5).contains(rect.bottomRight),
        isTrue,
        reason: '$where: "$text" ragt aus seinem Rahmen',
      );
    }
    if (box.overflow == TextOverflow.ellipsis) continue;
    expect(
      box.didExceedMaxLines ||
          box.getMinIntrinsicHeight(box.size.width) > box.size.height + 0.5,
      isFalse,
      reason: '$where: "$text" ist abgeschnitten',
    );
  }
}

void _expectTap(WidgetTester t, String key, Size screen) {
  final r = t.getRect(_key(key));
  expect(r.height, greaterThanOrEqualTo(48), reason: key);
  expect(r.bottom, lessThanOrEqualTo(screen.height), reason: key);
  expect(r.right, lessThanOrEqualTo(screen.width), reason: key);
  expect(r.left, greaterThanOrEqualTo(0), reason: key);
}

void main() {
  testWidgets('Alles bar: Zahl-Ansicht zeigt "Tisch 5" und 24,70; Bar 30: '
      'Rückgeld 5,30, "Fertig", Übersicht, Tisch frei', (t) async {
    await _pump(t);
    await _payAll(t);
    expect(textOf(t, const Key('order-pay-header')), 'Tisch 5');
    expect(textOf(t, const Key('cart-total')), '24,70 €');
    expect(_key('order-panel'), findsNothing);

    await _tap(t, 'pay-cash');
    await _tap(t, 'given-3000');
    await _tap(t, 'finish-sale');
    expect(textOf(t, const Key('change-done')), '5,30 €');
    expect(_in(_key('order-done'), 'Fertig'), findsOneWidget);
    expect(_key('next-bill'), findsNothing);
    expect(_key('next-customer'), findsNothing);

    await _tap(t, 'order-done');
    expect(_key('tables-screen'), findsOneWidget);
    expect((await _stored(t)).state, OrderState.closed);
    final rows = await queryRows(
      t,
      'SELECT order_id, order_name, total_cents FROM receipts',
    );
    expect(rows, [
      {'order_id': tisch5Id, 'order_name': 'Tisch 5', 'total_cents': 2470},
    ]);
    // Tisch 5 ist frei: ein Tipp öffnet eine neue, leere Bestellung.
    expect(_in(_key('table-tile-5'), '24,70 €'), findsNothing);
    expect(containerOf(t).read(cartTargetProvider), isA<InstantTarget>());
  });

  testWidgets('Getrennt: Rechnung 1 bar, Taste "Nächste Rechnung" führt zu '
      '"Getrennt" mit dem Rest; Rechnung 2 Karte mit Trinkgeld: "Fertig"', (
    t,
  ) async {
    await _pump(t, settings: (s) => s.copyWith(cardTipEnabled: true));
    final order = await _stored(t);
    await _paySplit(t, order, ['cola']);
    expect(textOf(t, const Key('cart-total')), '3,15 €');
    await _payCashExact(t);
    expect(_in(_key('next-bill'), 'Nächste Rechnung'), findsOneWidget);
    expect(_key('order-done'), findsNothing);

    await _tap(t, 'next-bill');
    expect(_key('split-screen'), findsOneWidget);
    expect(textOf(t, const Key('split-table-total')), '21,55 €');
    expect(
      _in(_key('split-table-${lineOfItem(order, 'cola').id}'), '1×'),
      findsOneWidget,
    );
    expect(containerOf(t).read(cartTargetProvider), isA<InstantTarget>());

    await _tap(t, 'split-take-all');
    await _tap(t, 'split-continue');
    expect(textOf(t, const Key('cart-total')), '21,55 €');
    await _tap(t, 'pay-card');
    await _tap(t, 'tip-pays-2200');
    await _tap(t, 'tip-go');
    expect(terminalOf(t).payments.single.amountCents, 2200);
    expect(textOf(t, const Key('tip-done')), 'davon Trinkgeld 0,45 €');
    expect(_in(_key('order-done'), 'Fertig'), findsOneWidget);
    await _tap(t, 'order-done');
    expect(_key('tables-screen'), findsOneWidget);
    expect((await _stored(t)).state, OrderState.closed);
    expect(await _receipts(t), 2);
    expect(
      await queryRows(
        t,
        'SELECT kind, amount_cents, tip_cents FROM payments ORDER BY kind',
      ),
      [
        {'kind': 'card', 'amount_cents': 2155, 'tip_cents': 45},
        {'kind': 'cash', 'amount_cents': 315, 'tip_cents': 0},
      ],
    );
  });

  testWidgets('Zeilen der Zahl-Ansicht: kein Plus und Minus, kein '
      'Wegwischen, kein "Bon leeren", links kein Artikelraster', (t) async {
    await _pump(
      t,
      settings: (s) => s.copyWith(
        openAmountAccess: FeatureAccess.all,
        depositReturnAccess: FeatureAccess.all,
        voucherEnabled: true,
      ),
    );
    await _payAll(t);
    final cart = cartOf(t);
    expect(cart.lines, hasLength(3));
    for (final l in cart.lines) {
      expect(_key('line-${l.lineId}'), findsOneWidget);
      expect(_key('qty-minus-${l.lineId}'), findsNothing);
      expect(_key('qty-plus-${l.lineId}'), findsNothing);
    }
    expect(textOf(t, Key('qty-${cart.lines.first.lineId}')), '2×');
    await t.fling(
      _key('line-${cart.lines.first.lineId}'),
      const Offset(-400, 0),
      2000,
    );
    await t.pumpAndSettle();
    expect(cartOf(t).lines, hasLength(3));
    expect(_key('clear-cart'), findsNothing);
    // Kein Kopf mit "Freier Betrag", "Pfand zurück", "Gutschein", "Mehr".
    for (final k in [
      'open-amount-button',
      'deposit-return-button',
      'voucher-button',
      'more-button',
      'back-to-tables',
    ]) {
      expect(_key(k), findsNothing, reason: k);
    }
    // Links kein Bonieren: keine Kategorien, keine Artikel.
    bool startsWith(Widget w, String p) {
      final k = w.key;
      return k is ValueKey<String> && k.value.startsWith(p);
    }

    expect(find.byWidgetPredicate((w) => startsWith(w, 'item-')), findsNothing);
    expect(find.byWidgetPredicate((w) => startsWith(w, 'cat-')), findsNothing);
    expect(_in(_key('order-pay'), 'Zahlen'), findsOneWidget);
    // "Gutschein einlösen" bleibt.
    expect(_key('pay-voucher'), findsOneWidget);
  });

  testWidgets('Rabatt 10 % auf den Bon und Gutschein einlösen gehen; '
      '"Zurück": beides weg, Bestellung unverändert', (t) async {
    await _pump(
      t,
      settings: (s) =>
          s.copyWith(discountAccess: FeatureAccess.all, voucherEnabled: true),
    );
    final staff = await staffOf(t);
    final voucher = await containerOf(t)
        .read(receiptRepositoryProvider)
        .finalizeCashSale(
          saleId: 'gutschein-1',
          cart: const Cart.empty().addVoucherSale(valueCents: 500),
          givenCents: 500,
          staff: staff,
        );
    final code = voucher.soldVouchers.single.code;
    final before = await _stored(t);
    final events = (await ordersOf(t).events(tisch5Id)).length;
    await _payAll(t);

    await _tap(t, 'discount-button');
    await _tap(t, 'discount-reason-regular');
    await _tap(t, 'discount-percent-10');
    await _tap(t, 'discount-apply');
    expect(_key('receipt-discount'), findsOneWidget);
    expect(textOf(t, const Key('cart-total')), '22,28 €');

    await _tap(t, 'pay-voucher');
    await tapKeys(t, code.split('').join(' '));
    await t.pumpAndSettle();
    await _tap(t, 'voucher-redeem-go');
    expect(_key('applied-voucher-0'), findsOneWidget);
    expect(textOf(t, const Key('due-amount')), '17,28 €');

    await _tap(t, 'order-pay-back');
    expect(_key('order-panel'), findsOneWidget);
    expect(textOf(t, const Key('order-total')), '24,70 €');
    expect(containerOf(t).read(cartTargetProvider), isA<OrderDraftTarget>());
    final after = await _stored(t);
    expect(
      [for (final l in after.lines) (l.id, l.openQuantity, l.paidQuantity)],
      [for (final l in before.lines) (l.id, l.openQuantity, l.paidQuantity)],
    );
    expect(after.isLocked, isFalse);
    expect((await ordersOf(t).events(tisch5Id)).length, events);
    expect(await _receipts(t), 1);

    await _tap(t, 'pay-order');
    await _tap(t, 'pay-all');
    expect(_key('receipt-discount'), findsNothing);
    expect(_key('applied-voucher-0'), findsNothing);
    expect(textOf(t, const Key('cart-total')), '24,70 €');
  });

  testWidgets('halber Sofort-Bon vorher: nach dem Zahlen von Tisch 5 liegt '
      'er noch unter "Sofort kassieren"', (t) async {
    await _pump(t);
    await _tap(t, 'instant-sale');
    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();
    await _tap(t, 'back-to-tables');
    final draft = await draftOf(t);
    expect(draft, isNotNull);

    await _payAll(t);
    expect(await draftOf(t), draft);
    await _payCashExact(t);
    expect(await draftOf(t), draft);
    await _tap(t, 'order-done');
    expect(await draftOf(t), draft);

    await _tap(t, 'instant-sale');
    expect(
      [for (final l in cartOf(t).lines) (l.item.id, l.quantity)],
      [('teigtaschen', 1)],
    );
    expect(await draftOf(t), draft);
  });

  testWidgets('Karte unklar: Übersicht mit gesperrter Kachel, Blatt nennt '
      '"Tisch 5"; "Nicht bezahlt": Kachel wieder offen mit 24,70; '
      '"Bezahlt": Bon, Tisch frei', (t) async {
    await _pump(t);
    final draftBefore = await draftOf(t);
    terminalOf(t).next = const CardUnknown();
    await _payAll(t);
    await _tap(t, 'pay-card');
    expect(_key('unclear-card'), findsOneWidget);
    expect(textOf(t, const Key('unclear-order')), 'Tisch 5');
    expect(_key('tables-screen'), findsOneWidget);
    expect(_in(_key('table-tile-5'), 'Kartenzahlung offen'), findsOneWidget);
    expect((await _stored(t)).isLocked, isTrue);

    await _tap(t, 'unclear-not-paid');
    expect(
      textOf(t, const Key('unclear-effect')),
      'Die Kassa verwirft die Zahlung. Tisch 5 bleibt offen und lässt sich '
      'neu kassieren; der Bon auf der Kassa bleibt, wie er ist.',
    );
    await _tap(t, 'unclear-confirm');
    expect(_key('unclear-card'), findsNothing);
    expect(_in(_key('table-tile-5'), '24,70 €'), findsOneWidget);
    expect(_in(_key('table-tile-5'), 'Kartenzahlung offen'), findsNothing);
    expect((await _stored(t)).isLocked, isFalse);
    expect(await _receipts(t), 0);
    expect(cartOf(t).isEmpty, isTrue);
    expect(await draftOf(t), draftBefore);

    await _payAll(t);
    await _tap(t, 'pay-card');
    expect(textOf(t, const Key('unclear-order')), 'Tisch 5');
    await _tap(t, 'unclear-paid');
    expect(
      textOf(t, const Key('unclear-effect')),
      'Die Kassa schreibt den Bon als Kartenzahlung und druckt ihn. Die Stück '
      'von Tisch 5 sind dann bezahlt.',
    );
    await _tap(t, 'unclear-confirm');
    expect(_key('unclear-card'), findsNothing);
    expect(await _receipts(t), 1);
    expect((await _stored(t)).state, OrderState.closed);
    expect(_in(_key('table-tile-5'), '24,70 €'), findsNothing);
    expect(await draftOf(t), draftBefore);
  });

  testWidgets('zwei schnelle Tipps auf "Passend": ein Bon', (t) async {
    await _pump(t);
    await _payAll(t);
    await _tap(t, 'pay-cash');
    await _tap(t, 'given-2470');
    await t.tap(_key('finish-sale'));
    await t.tap(_key('finish-sale'), warnIfMissed: false);
    await t.pumpAndSettle();
    expect(await _receipts(t), 1);
    expect(await _units(t), {
      'cola': (0, 2),
      'huhn-bowl': (0, 1),
      'teigtaschen': (0, 1),
    });
    expect(_key('order-done'), findsOneWidget);
  });

  testWidgets('Stück inzwischen storniert (Datenbank direkt): Hinweis "hat '
      'sich geändert", kein Bon', (t) async {
    await _pump(t);
    await _payAll(t);
    await cancelOne(ordersOf(t), await _stored(t), 'cola');
    await t.pumpAndSettle();
    await _payCashExact(t);
    expect(
      textOf(t, const Key('order-pay-changed')),
      'Diese Bestellung hat sich geändert. Bitte neu wählen.',
    );
    expect(_key('order-pay-header'), findsNothing);
    expect(_key('order-panel'), findsOneWidget);
    expect(await _receipts(t), 0);
    // Keine Belegnummer verbraucht, keine Signatur.
    expect(await queryRows(t, 'SELECT COUNT(*) AS n FROM receipt_lines'), [
      {'n': 0},
    ]);
    expect((await _stored(t)).isLocked, isFalse);
    expect(await _units(t), {
      'cola': (1, 0),
      'huhn-bowl': (1, 0),
      'teigtaschen': (1, 0),
    });
  });

  testWidgets('Stück inzwischen storniert, Karte: Hinweis "hat sich '
      'geändert", das Terminal erfährt nichts', (t) async {
    await _pump(t);
    await _payAll(t);
    await cancelOne(ordersOf(t), await _stored(t), 'cola');
    await t.pumpAndSettle();
    await _tap(t, 'pay-card');
    expect(
      textOf(t, const Key('order-pay-changed')),
      'Diese Bestellung hat sich geändert. Bitte neu wählen.',
    );
    expect(_key('order-panel'), findsOneWidget);
    expect(terminalOf(t).payments, isEmpty);
    expect(await _receipts(t), 0);
    expect((await _stored(t)).isLocked, isFalse);
  });

  testWidgets('Summe 0 nach Rabatt 100 %: "Abschließen" schreibt den Bon, '
      'Stück bezahlt', (t) async {
    await _pump(
      t,
      settings: (s) => s.copyWith(discountAccess: FeatureAccess.all),
    );
    final order = await _stored(t);
    await _paySplit(t, order, ['huhn-bowl', 'teigtaschen']);
    await _tap(t, 'discount-button');
    await _tap(t, 'discount-reason-invitation');
    await _tap(t, 'discount-apply');
    expect(textOf(t, const Key('cart-total')), '0,00 €');
    await _tap(t, 'finish-free');
    expect(await _receipts(t), 1);
    expect(await _units(t), {
      'cola': (2, 0),
      'huhn-bowl': (0, 1),
      'teigtaschen': (0, 1),
    });
    expect(_key('next-bill'), findsOneWidget);
  });

  testWidgets('digitaler Beleg und "Rechnung an Firma" stehen nach dem '
      'Bezahlen wie heute da', (t) async {
    await _pump(
      t,
      base: await serverKassaOverrides(
        base: [
          ...await memoryOverrides(
            clock: FixedClock(DateTime(2026, 11, 17, 18, 42)),
          ),
          ...fakeSignatureOverrides(FakeSignatureUnit()),
        ],
      ),
    );
    await seedLive(t);
    await setSettings(
      t,
      (s) => s.copyWith(
        receiptMode: ReceiptMode.printAndDigital,
        invoiceEnabled: true,
      ),
    );
    await pairRegister(t);
    await _payAll(t);
    await _payCashExact(t);
    expect(_key('receipt-qr-wait'), findsOneWidget);
    expect(_key('invoice-button'), findsOneWidget);
    expect(_key('order-done'), findsOneWidget);
  });

  testWidgets('Küche druckt beim Zahlen nichts', (t) async {
    final kitchen = await _pump(t);
    final jobs = printerOf(t).printedJobs.length;
    await _payAll(t);
    await _payCashExact(t);
    expect(kitchen.calls, isEmpty);
    expect(printerOf(t).printedJobs.skip(jobs).map((j) => j.kind), ['receipt']);
  });

  testWidgets('"Zurück" des Tablets in der Zahl-Ansicht: zur Bestellung', (
    t,
  ) async {
    await _pump(t);
    await _payAll(t);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(_key('order-pay-header'), findsNothing);
    expect(_key('order-panel'), findsOneWidget);
    expect(containerOf(t).read(cartTargetProvider), isA<OrderDraftTarget>());
  });

  testWidgets('unklare Kartenzahlung einer Bestellung, deren Bon sich nicht '
      'bauen lässt: Hinweis nennt "Tisch 5" statt der Speisekarte; "Nein" '
      'gibt die Bestellung frei', (t) async {
    await _pump(t);
    final order = await _stored(t);
    final draftBefore = await draftOf(t);
    await containerOf(t)
        .read(cardPaymentRepositoryProvider)
        .begin(
          paymentId: 'karte-kaputt',
          cart: billOf(order),
          staff: await staffOf(t),
          orderId: tisch5Id,
        );
    // Der Betrag passt nicht mehr zum Bon.
    final db = containerOf(t).read(databaseProvider);
    await db.customUpdate(
      "UPDATE pending_card_payments SET amount_cents = amount_cents + 1, "
      "state = 'unknown' WHERE id = 'karte-kaputt'",
      updates: {db.pendingCardPaymentRows},
    );
    await t.pumpAndSettle();
    expect(_key('unclear-card'), findsOneWidget);
    expect(textOf(t, const Key('unclear-order')), 'Tisch 5');
    final note = textOf(t, const Key('unclear-unreadable'));
    expect(note, contains('Tisch 5 bleibt offen und lässt sich neu kassieren'));
    expect(note, isNot(contains('frei')));
    expect(note, isNot(contains('Speisekarte')));
    expect(_key('unclear-paid'), findsNothing);
    await _tap(t, 'unclear-not-paid');
    await _tap(t, 'unclear-confirm');
    expect(_key('unclear-card'), findsNothing);
    expect((await _stored(t)).isLocked, isFalse);
    expect(await draftOf(t), draftBefore);
    await _payAll(t);
  });

  testWidgets('unklare Kartenzahlung vom Sofort-Bon, bestätigt während eine '
      'Bestellung offen ist: der Bon der Bestellung kommt nicht in den '
      'Sofort-Bon, der andere Sofort-Bon bleibt', (t) async {
    await _pump(t);
    final other = const Cart.empty().add(teigtaschen);
    await containerOf(t)
        .read(settingsRepositoryProvider)
        .writeDraft(jsonEncode(other.toJson()));
    await _tap(t, 'table-tile-5');
    await tapItem(t, 'cola');
    await t.pumpAndSettle();
    expect(containerOf(t).read(cartTargetProvider), isA<OrderDraftTarget>());
    await containerOf(t)
        .read(cardPaymentRepositoryProvider)
        .begin(
          paymentId: 'karte-sofort',
          cart: const Cart.empty().add(cola).add(cola),
          staff: await staffOf(t),
        );
    await containerOf(t)
        .read(cardPaymentRepositoryProvider)
        .markUnknown('karte-sofort');
    await t.pumpAndSettle();
    await _tap(t, 'unclear-paid');
    await _tap(t, 'unclear-confirm');
    expect(_key('unclear-card'), findsNothing);
    expect(await _receipts(t), 1);
    expect(await draftOf(t), jsonEncode(other.toJson()));
    expect(
      [for (final l in cartOf(t).lines) (l.item.id, l.quantity)],
      [('cola', 1)],
    );
    expect(
      [for (final l in (await _stored(t)).draft.lines) l.item.id],
      ['cola'],
    );
  });

  testWidgets('Bestellung inzwischen von einer anderen Kartenzahlung '
      'gesperrt: "Karte" sagt "konnte nicht gestartet werden", nicht '
      '"hat sich geändert"; das Terminal erfährt nichts', (t) async {
    await _pump(t);
    await _payAll(t);
    // In Stufe 2 nicht über den Bildschirm erreichbar (siehe Bericht); so
    // sähe es etwa mit einer zweiten Kassa aus.
    await ordersOf(t).lockForPayment(cart: cartOf(t), paymentId: 'andere');
    final receipts = await _receipts(t);
    await _tap(t, 'pay-card');
    expect(terminalOf(t).payments, isEmpty);
    expect(_key('order-pay-changed'), findsNothing);
    expect(
      _in(
        _key('card-message'),
        'Die Kartenzahlung konnte nicht gestartet werden.',
      ),
      findsOneWidget,
    );
    expect(_key('order-pay-header'), findsOneWidget);
    expect(await _receipts(t), receipts);
    expect((await _stored(t)).lockedByPaymentId, 'andere');
  });

  for (final gesture in [false, true]) {
    final how = gesture ? 'Zurück des Tablets' : '"Zurück"';
    testWidgets('"Nächste Rechnung", dann $how in "Getrennt": die Bestellung '
        'mit ihrem Entwurf; ein Artikel landet an der Bestellung, der '
        'Sofort-Bon bleibt', (t) async {
      await _pump(t);
      final other = const Cart.empty().add(teigtaschen);
      await containerOf(t)
          .read(settingsRepositoryProvider)
          .writeDraft(jsonEncode(other.toJson()));
      final order = await _stored(t);
      await _paySplit(t, order, ['cola']);
      await _payCashExact(t);
      await _tap(t, 'next-bill');
      expect(_key('split-screen'), findsOneWidget);

      if (gesture) {
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
      } else {
        await _tap(t, 'split-back');
      }
      expect(_key('order-panel'), findsOneWidget);
      expect(
        containerOf(t).read(cartTargetProvider),
        isA<OrderDraftTarget>().having((x) => x.orderId, 'orderId', tisch5Id),
      );
      expect(cartOf(t).lines, isEmpty);
      expect(await draftOf(t), jsonEncode(other.toJson()));

      await tapItem(t, 'cola');
      await t.pumpAndSettle();
      expect(
        [for (final l in cartOf(t).lines) (l.item.id, l.quantity)],
        [('cola', 1)],
      );
      expect(
        [for (final l in (await _stored(t)).draft.lines) l.item.id],
        ['cola'],
      );
      expect(await draftOf(t), jsonEncode(other.toJson()));
    });
  }

  testWidgets('"Zurück" der Zahl-Ansicht, die Bestellung lässt sich nicht '
      'lesen: Übersicht, der Bon ist der Sofort-Bon', (t) async {
    await _pump(t, gated: true);
    await _payAll(t);
    _orders(t).gate = () async => throw StateError('Datenbank weg');
    await _tap(t, 'order-pay-back');
    expect(_key('tables-screen'), findsOneWidget);
    expect(containerOf(t).read(cartTargetProvider), isA<InstantTarget>());
    _orders(t).gate = null;
    await _tap(t, 'table-tile-5');
    expect(_key('order-panel'), findsOneWidget);
  });

  testWidgets('"Nächste Rechnung", die Bestellung lässt sich nicht lesen: '
      'Übersicht, der Bon ist der Sofort-Bon', (t) async {
    await _pump(t, gated: true);
    final order = await _stored(t);
    await _paySplit(t, order, ['cola']);
    await _payCashExact(t);
    expect(_key('next-bill'), findsOneWidget);
    _orders(t).gate = () async => throw StateError('Datenbank weg');
    await _tap(t, 'next-bill');
    expect(_key('tables-screen'), findsOneWidget);
    expect(containerOf(t).read(cartTargetProvider), isA<InstantTarget>());
  });

  testWidgets('Zurück des Tablets im Blatt "Bar", das Lesen hängt: '
      '"Passend" schreibt keinen Bon', (t) async {
    await _pump(t, gated: true);
    await _payAll(t);
    await _tap(t, 'pay-cash');
    final receipts = await _receipts(t);
    final hang = Completer<void>();
    _orders(t).gate = () => hang.future;
    // Mit offenem Blatt nimmt die linke Fläche keinen Tipp; es bleibt das
    // Zurück des Tablets.
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(_key('order-pay-header'), findsOneWidget);
    expect(_key('finish-sale'), findsOneWidget);
    await _tryTap(t, 'finish-sale');
    expect(await _receipts(t), receipts);
    _orders(t).gate = null;
    hang.complete();
    await t.pumpAndSettle();
    expect(_key('order-panel'), findsOneWidget);
    expect(await _receipts(t), receipts);
    expect((await _stored(t)).hasOpen, isTrue);
  });

  testWidgets('"Zurück" getippt, das Lesen hängt: "Karte" startet nichts', (
    t,
  ) async {
    await _pump(t, gated: true);
    await _payAll(t);
    final hang = Completer<void>();
    _orders(t).gate = () => hang.future;
    await _tap(t, 'order-pay-back');
    await _tryTap(t, 'pay-card');
    await _tryTap(t, 'pay-cash');
    expect(terminalOf(t).payments, isEmpty);
    expect(_key('finish-sale'), findsNothing);
    _orders(t).gate = null;
    hang.complete();
    await t.pumpAndSettle();
    expect(_key('order-panel'), findsOneWidget);
    expect(terminalOf(t).payments, isEmpty);
  });

  for (final language in AppLanguage.values) {
    testWidgets('${language.name}, große Schrift, 1024 x 600: kein '
        'Überlauf', (t) async {
      const screen = Size(1024, 600);
      await _pump(t, size: screen, textScale: 1.3, language: language);
      final order = await _stored(t);
      await _paySplit(t, order, ['cola']);
      _expectClean(t, '${language.name}: Zahl-Ansicht');
      for (final k in ['order-pay-back', 'pay-cash', 'pay-card']) {
        _expectTap(t, k, screen);
      }
      await _payCashExact(t);
      _expectClean(t, '${language.name}: Bezahlt, Nächste Rechnung');
      _expectTap(t, 'next-bill', screen);
      await _tap(t, 'next-bill');
      await _tap(t, 'split-take-all');
      await _tap(t, 'split-continue');
      await _payCashExact(t);
      _expectClean(t, '${language.name}: Bezahlt, Fertig');
      _expectTap(t, 'order-done', screen);
    });
  }
}
