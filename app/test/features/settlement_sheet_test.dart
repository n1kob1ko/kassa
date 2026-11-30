// Stufe 4a, Task 9: das Blatt "Abrechnung" (Spec 5.5), "Meine Abrechnung" in
// "Bons", "Alle übergeben" (Spec 5.2) und die Karte "Mitarbeiter heute" im
// Abschluss.

import 'dart:async';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/money.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/features/close/settlement_sheet.dart';
import 'package:kassa/features/login/session.dart';
import 'package:material_ui/material_ui.dart';

import '../support/close_pump.dart';
import '../support/demo_fixtures.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';
import '../support/sales.dart' show cartCard;

Finder _key(String key) => find.byKey(Key(key));

Finder _in(String row, String text) =>
    find.descendant(of: _key(row), matching: find.text(text));

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.pumpAndSettle();
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

final _cola = const Cart.empty().add(cola);
final _colaCents = _cola.totalCents;
final _cardCents = cartCard.totalCents;

Future<void> _cash(WidgetTester t, String id, Staff staff, {Cart? cart}) async {
  final c = cart ?? _cola;
  await containerOf(t)
      .read(receiptRepositoryProvider)
      .finalizeCashSale(
        saleId: id,
        cart: c,
        givenCents: c.totalCents,
        staff: staff,
      );
  await t.pumpAndSettle();
}

Future<void> _card(
  WidgetTester t,
  String id,
  Staff staff, {
  int tipCents = 0,
}) async {
  await containerOf(t)
      .read(receiptRepositoryProvider)
      .finalizeCardSale(
        saleId: id,
        cart: cartCard,
        staff: staff,
        provider: 'sumup',
        txCode: 'TX-$id',
        cardScheme: 'VISA',
        cardLast4: '4242',
        tipCents: tipCents,
      );
  await t.pumpAndSettle();
}

Future<void> _table(WidgetTester t, Staff staff, int number) async {
  await ordersOf(t).placeRound(
    orderId: 'bestellung-table-$number',
    kind: OrderKind.table,
    number: number,
    roundId: 'runde-$number',
    lines: const Cart.empty().add(cola).add(teigtaschen),
    staff: staff,
    kitchenOn: false,
    kitchenSkipCategories: const {},
  );
  await t.pumpAndSettle();
}

Future<void> _openMine(WidgetTester t) async {
  await t.tap(_key('tab-Bons'));
  await t.pumpAndSettle();
  await _tap(t, 'bons-my-settlement');
}

Future<void> _login(WidgetTester t, String pin) async {
  expect(await containerOf(t).read(sessionProvider.notifier).login(pin), true);
  await t.pumpAndSettle();
}

/// Der Chef ist schon angemeldet.
class _ChefSession extends SessionController {
  @override
  Staff? build() =>
      const Staff(id: 'x', name: 'Chef', role: StaffRole.chef);
}

/// Eine Ablage, bei der "Alle übergeben" scheitert.
class _FailingOrders extends OrderRepository {
  _FailingOrders(super.db, super.clock, super.days);

  @override
  Future<({List<String> handed, int skippedLocked})> handOverAll({
    required String fromId,
    required Staff to,
    required Staff by,
  }) => throw StateError('kaputt');
}

void main() {
  testWidgets('"Meine Abrechnung" bei Restaurant da, bei Imbiss nicht', (
    t,
  ) async {
    await pumpRestaurant(t);
    await t.tap(_key('tab-Bons'));
    await t.pumpAndSettle();
    expect(_key('bons-my-settlement'), findsOneWidget);
    expect(find.text('Meine Abrechnung'), findsOneWidget);
    expect(t.getSize(_key('bons-my-settlement')).height, greaterThanOrEqualTo(56));

    await setSettings(t, (s) => s.copyWith(registerKind: RegisterKind.imbiss));
    expect(_key('bons-my-settlement'), findsNothing);
  });

  testWidgets('Anna sieht ihre Zahlen; "Bar abzugeben" = Bar (Schalter aus)', (
    t,
  ) async {
    await pumpRestaurant(t);
    final anna = await staffOf(t);
    final chef = await staffOf(t, '4711');
    await _cash(t, 'a1', anna);
    await _cash(t, 'a2', anna);
    await _card(t, 'a3', anna, tipCents: 120);
    await _cash(t, 'c1', chef);
    await _openMine(t);

    expect(_key('settlement-sheet'), findsOneWidget);
    expect(find.text('Abrechnung'), findsOneWidget);
    expect(textOf(t, Key('settlement-who')), startsWith('Anna · '));
    expect(_in('settlement-receipts', '3'), findsOneWidget);
    expect(_in('settlement-cash', formatEuro(2 * _colaCents)), findsOneWidget);
    expect(_in('settlement-card', formatEuro(_cardCents)), findsOneWidget);
    expect(_in('settlement-voucher', formatEuro(0)), findsOneWidget);
    expect(
      _in('settlement-total', formatEuro(2 * _colaCents + _cardCents)),
      findsOneWidget,
    );
    expect(_in('settlement-tip', formatEuro(120)), findsOneWidget);
    expect(
      textOf(t, Key('settlement-cash-due-amount')),
      formatEuro(2 * _colaCents),
    );
    expect(_key('settlement-tip-owed'), findsNothing);
    // Nichts von dem Chef.
    expect(find.textContaining('Chef ·'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Schalter an: "Bar abzugeben" = Bar minus Trinkgeld; höheres '
      'Trinkgeld: 0,00 € und der Satz darunter', (t) async {
    await pumpRestaurant(t);
    final anna = await staffOf(t);
    await setSettings(t, (s) => s.copyWith(tipPayoutCash: true));
    await _cash(t, 'a1', anna);
    await _cash(t, 'a2', anna);
    await _card(t, 'a3', anna, tipCents: 120);
    await _openMine(t);

    expect(
      textOf(t, Key('settlement-cash-due-amount')),
      formatEuro(2 * _colaCents - 120),
    );
    expect(_key('settlement-tip-owed'), findsNothing);

    // Mehr Trinkgeld als Bar: Anna hat nur Karte und ein Mal Bar.
    await t.tap(_key('settlement-back'));
    await t.pumpAndSettle();
    await _card(t, 'a4', anna, tipCents: 2000);
    await _tap(t, 'bons-my-settlement');
    expect(textOf(t, Key('settlement-cash-due-amount')), formatEuro(0));
    final owed = 120 + 2000 - 2 * _colaCents;
    expect(
      textOf(t, Key('settlement-tip-owed')),
      'Du bekommst noch ${formatEuro(owed)} Trinkgeld.',
    );
  });

  testWidgets('ohne Storno keine Zeile "Storniert"; ohne offene Tische keine '
      'Zeile "Noch offen"; mit beidem sind sie da', (t) async {
    await pumpRestaurant(t);
    final anna = await staffOf(t);
    final chef = await staffOf(t, '4711');
    await _cash(t, 'a1', anna);
    await _openMine(t);
    expect(_key('settlement-voided'), findsNothing);
    expect(_key('settlement-open'), findsNothing);
    expect(_key('settlement-hand-over-all'), findsNothing);

    await t.tap(_key('settlement-back'));
    await t.pumpAndSettle();
    await _cash(t, 'a2', anna);
    await containerOf(t)
        .read(receiptRepositoryProvider)
        .voidReceipt('a2', staff: chef);
    await _table(t, anna, 4);
    await t.pumpAndSettle();
    await _tap(t, 'bons-my-settlement');

    expect(_in('settlement-voided', formatEuro(_colaCents)), findsOneWidget);
    expect(_in('settlement-open', '1 Tisch'), findsOneWidget);
    expect(
      _in('settlement-open', formatEuro(_colaCents + teigtaschen.priceCents)),
      findsOneWidget,
    );
    expect(_key('settlement-hand-over-all'), findsOneWidget);
    expect(
      t.getSize(_key('settlement-hand-over-all')).height,
      greaterThanOrEqualTo(56),
    );
    // Storniert ist oben schon abgezogen.
    expect(_in('settlement-receipts', '1'), findsOneWidget);
    expect(_in('settlement-cash', formatEuro(_colaCents)), findsOneWidget);
  });

  testWidgets('"Alle übergeben" an den Chef: die Zeile verschwindet, die '
      'Meldung nennt 3 Tische; "Rückgängig" gibt alle zurück', (t) async {
    await pumpRestaurant(t);
    final anna = await staffOf(t);
    final chef = await staffOf(t, '4711');
    for (final n in [3, 4, 5]) {
      await _table(t, anna, n);
    }
    await _openMine(t);
    expect(_in('settlement-open', '3 Tische'), findsOneWidget);

    await _tap(t, 'settlement-hand-over-all');
    expect(_key('hand-over-all-sheet'), findsOneWidget);
    // Anna selbst steht nicht in der Liste.
    expect(_key('hand-over-to-${anna.id}'), findsNothing);
    expect(
      t.getSize(_key('hand-over-to-${chef.id}')).height,
      greaterThanOrEqualTo(56),
    );
    await _tap(t, 'hand-over-to-${chef.id}');

    expect(_key('hand-over-all-sheet'), findsNothing);
    expect(_key('settlement-sheet'), findsOneWidget);
    expect(_key('settlement-open'), findsNothing);
    expect(find.text('3 Tische gehören jetzt Chef.'), findsOneWidget);
    for (final n in [3, 4, 5]) {
      final o = (await ordersOf(t).find('bestellung-table-$n'))!;
      expect(o.ownerId, chef.id);
    }

    await _tap(t, 'undo');
    expect(_in('settlement-open', '3 Tische'), findsOneWidget);
    for (final n in [3, 4, 5]) {
      final o = (await ordersOf(t).find('bestellung-table-$n'))!;
      expect(o.ownerId, anna.id);
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('nach dem Tagesabschluss: "Noch offen" und "Alle übergeben" '
      'stehen für den offenen Tisch da', (t) async {
    await pumpRestaurant(t);
    final anna = await staffOf(t);
    final chef = await staffOf(t, '4711');
    await _table(t, anna, 3);
    await containerOf(t)
        .read(dayRepositoryProvider)
        .close(countedCents: 0, leftInDrawerCents: 0, staff: chef);
    await t.pumpAndSettle();

    await _openMine(t);
    expect(_in('settlement-open', '1 Tisch'), findsOneWidget);
    expect(find.text('Noch offen'), findsOneWidget);
    expect(_key('settlement-hand-over-all'), findsOneWidget);
    expect(find.text('Alle übergeben'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('"Alle übergeben" lässt einen gesperrten Tisch aus und sagt es',
      (t) async {
    await pumpRestaurant(t);
    final anna = await staffOf(t);
    final chef = await staffOf(t, '4711');
    for (final n in [3, 4]) {
      await _table(t, anna, n);
    }
    await containerOf(t).read(databaseProvider).customStatement(
      "UPDATE orders SET locked_by_payment_id = 'zahlung' "
      "WHERE id = 'bestellung-table-4'",
    );
    await _openMine(t);
    await _tap(t, 'settlement-hand-over-all');
    await _tap(t, 'hand-over-to-${chef.id}');

    expect(
      find.text('1 Tisch gehört jetzt Chef. 1 nicht: Kartenzahlung offen.'),
      findsOneWidget,
    );
    expect(_in('settlement-open', '1 Tisch'), findsOneWidget);
    await _tap(t, 'undo');
    expect((await ordersOf(t).find('bestellung-table-3'))!.ownerId, anna.id);
    expect(t.takeException(), isNull);
  });

  testWidgets('Chef: Karte "Mitarbeiter heute" mit Anna und Chef; Tipp auf '
      'Anna zeigt Annas Blatt', (t) async {
    await pumpRestaurant(t);
    final anna = await staffOf(t);
    final chef = await staffOf(t, '4711');
    await _cash(t, 'a1', anna);
    await _cash(t, 'a2', anna);
    await _cash(t, 'c1', chef);
    await _login(t, '4711');
    await containerOf(t).read(dayRepositoryProvider).setOpeningFloat(15000);
    await openClose(t);

    expect(_key('close-staff-card'), findsOneWidget);
    expect(find.text('Mitarbeiter heute'), findsOneWidget);
    expect(_in('close-staff-${anna.id}', 'Anna'), findsOneWidget);
    expect(
      _in('close-staff-${anna.id}', formatEuro(2 * _colaCents)),
      findsOneWidget,
    );
    expect(_in('close-staff-${chef.id}', 'Chef'), findsOneWidget);
    expect(
      _in('close-staff-${chef.id}', formatEuro(_colaCents)),
      findsOneWidget,
    );
    expect(
      t.getSize(_key('close-staff-${anna.id}')).height,
      greaterThanOrEqualTo(56),
    );

    await _tap(t, 'close-staff-${anna.id}');
    expect(_key('settlement-sheet'), findsOneWidget);
    expect(textOf(t, Key('settlement-who')), startsWith('Anna · '));
    expect(_in('settlement-cash', formatEuro(2 * _colaCents)), findsOneWidget);
  });

  testWidgets('Chef sieht bei Annas Blatt den Satz mit ihrem Namen', (t) async {
    await pumpRestaurant(t);
    final anna = await staffOf(t);
    await setSettings(t, (s) => s.copyWith(tipPayoutCash: true));
    await _card(t, 'a1', anna, tipCents: 700);
    await _login(t, '4711');
    await containerOf(t).read(dayRepositoryProvider).setOpeningFloat(15000);
    await openClose(t);
    await _tap(t, 'close-staff-${anna.id}');

    expect(textOf(t, Key('settlement-cash-due-amount')), formatEuro(0));
    expect(
      textOf(t, Key('settlement-tip-owed')),
      'Anna bekommt noch ${formatEuro(700)} Trinkgeld.',
    );
  });

  testWidgets('Mitarbeiter sieht die Karte nicht und kommt nicht in eine '
      'fremde Abrechnung', (t) async {
    await pumpRestaurant(t);
    final anna = await staffOf(t);
    final chef = await staffOf(t, '4711');
    await _cash(t, 'a1', anna);
    await _cash(t, 'c1', chef);

    // Anna ist kein Chef: der Abschluss fehlt, die Karte also auch.
    expect(_key('tab-Abschluss'), findsNothing);
    expect(_key('close-staff-card'), findsNothing);

    // Die fremde Abrechnung öffnet sich auf keinem Weg.
    await t.tap(_key('tab-Bons'));
    await t.pumpAndSettle();
    final context = t.element(_key('bons-my-settlement'));
    await showSettlementSheet(context, staffId: chef.id, staffName: 'Chef');
    await t.pumpAndSettle();
    expect(_key('settlement-sheet'), findsNothing);
  });

  testWidgets('nur der Chef selbst hat Bons: keine Karte; nur Anna hat Bons: '
      'Karte mit Anna', (t) async {
    await pumpRestaurant(t);
    final chef = await staffOf(t, '4711');
    await _cash(t, 'c1', chef);
    await _login(t, '4711');
    await containerOf(t).read(dayRepositoryProvider).setOpeningFloat(15000);
    await openClose(t);
    expect(_key('close-staff-card'), findsNothing);
  });

  testWidgets('nur Anna hat Bons: der Chef sieht die Karte mit Anna', (
    t,
  ) async {
    await pumpRestaurant(t);
    final anna = await staffOf(t);
    await _cash(t, 'a1', anna);
    await _login(t, '4711');
    await containerOf(t).read(dayRepositoryProvider).setOpeningFloat(15000);
    await openClose(t);
    expect(_key('close-staff-card'), findsOneWidget);
    expect(_key('close-staff-${anna.id}'), findsOneWidget);
    expect(_key('close-staff-${(await staffOf(t, '4711')).id}'), findsNothing);
  });

  testWidgets('bei Imbiss steht die Karte nicht', (t) async {
    await pumpRestaurant(t);
    final anna = await staffOf(t);
    await _cash(t, 'a1', anna);
    await setSettings(t, (s) => s.copyWith(registerKind: RegisterKind.imbiss));
    await _login(t, '4711');
    await containerOf(t).read(dayRepositoryProvider).setOpeningFloat(15000);
    await openClose(t);
    expect(_key('close-staff-card'), findsNothing);
  });

  testWidgets('1024 x 600, Schrift 1,3, Arabisch: alle Zeilen erreichbar, '
      '"Bar abzugeben" bleibt sichtbar', (t) async {
    await pumpRestaurant(t, size: const Size(1024, 600), textScale: 1.3);
    final anna = await staffOf(t);
    final chef = await staffOf(t, '4711');
    await setSettings(
      t,
      (s) => s.copyWith(language: AppLanguage.ar, tipPayoutCash: true),
    );
    await _cash(t, 'a1', anna);
    await _card(t, 'a2', anna, tipCents: 900);
    await _cash(t, 'a3', anna);
    await containerOf(t)
        .read(receiptRepositoryProvider)
        .voidReceipt('a3', staff: chef);
    await _table(t, anna, 4);
    await t.tap(_key('tab-Bons'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    // Die Taste ist erreichbar (in der Zeile oder darüber).
    await _tap(t, 'bons-my-settlement');

    final screen = t.view.physicalSize;
    for (final key in [
      'settlement-receipts',
      'settlement-cash',
      'settlement-card',
      'settlement-voucher',
      'settlement-total',
      'settlement-tip',
      'settlement-voided',
      'settlement-open',
      'settlement-hand-over-all',
    ]) {
      await t.ensureVisible(_key(key));
      await t.pumpAndSettle();
      final rect = t.getRect(_key(key));
      expect(rect.top, greaterThanOrEqualTo(0), reason: key);
      expect(rect.bottom, lessThanOrEqualTo(screen.height), reason: key);
    }
    final due = t.getRect(_key('settlement-cash-due-amount'));
    expect(due.bottom, lessThanOrEqualTo(screen.height));
    expect(due.top, greaterThanOrEqualTo(0));
    expect(_key('settlement-tip-owed'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Platzhalter in der Form der Zeilen, bis die Zahlen da sind', (
    t,
  ) async {
    await pumpRestaurant(t);
    await t.tap(_key('tab-Bons'));
    await t.pumpAndSettle();
    await t.tap(_key('bons-my-settlement'));
    await t.pump();
    expect(_key('settlement-loading'), findsOneWidget);
    expect(_key('settlement-cash-due-loading'), findsOneWidget);
    await t.pumpAndSettle();
    expect(_key('settlement-loading'), findsNothing);
    expect(_key('settlement-cash-due-amount'), findsOneWidget);
  });

  testWidgets('keine zweite Person: "Noch offen" bleibt, "Alle übergeben" '
      'fehlt', (t) async {
    await pumpRestaurant(t);
    final anna = await staffOf(t);
    final chef = await staffOf(t, '4711');
    await _table(t, anna, 4);
    await containerOf(t).read(databaseProvider).customStatement(
      "DELETE FROM staff WHERE id = '${chef.id}'",
    );
    await _openMine(t);
    expect(_in('settlement-open', '1 Tisch'), findsOneWidget);
    expect(_key('settlement-hand-over-all'), findsNothing);
    expect(t.takeException(), isNull);
  });

  for (final (size, scale) in [
    (const Size(1280, 800), 1.0),
    (const Size(1024, 600), 1.3),
  ]) {
    for (final lang in AppLanguage.values) {
      testWidgets('Bons: der Tag bleibt ganz lesbar ($size, $scale, '
          '${lang.name})', (t) async {
        await pumpRestaurant(t, size: size, textScale: scale);
        await setSettings(t, (s) => s.copyWith(language: lang));
        await t.tap(_key('tab-Bons'));
        await t.pumpAndSettle();
        final day = _key('bons-day');
        expect(day, findsOneWidget);
        final paragraph = t.renderObject<RenderParagraph>(day);
        if (size.width > 1100) {
          // Der Tag steht ganz da (die Taste in der Zeile oder darüber).
          expect(paragraph.didExceedMaxLines, isFalse);
        } else {
          // Kein Platz für beides: die Kopfzeile bleibt wie ohne die Taste,
          // die Taste steht in einer eigenen Zeile darüber.
          expect(
            t.getRect(_key('bons-my-settlement')).bottom,
            lessThanOrEqualTo(t.getRect(day).top),
          );
        }
        expect(t.takeException(), isNull);
      });
    }
  }

  testWidgets('"Alle übergeben" scheitert: der Hinweis steht da, die Tische '
      'bleiben', (t) async {
    await pumpRestaurant(
      t,
      extra: [
        orderRepositoryProvider.overrideWith(
          (ref) => _FailingOrders(
            ref.watch(databaseProvider),
            ref.watch(clockProvider),
            ref.watch(dayRepositoryProvider),
          ),
        ),
      ],
    );
    final anna = await staffOf(t);
    final chef = await staffOf(t, '4711');
    await _table(t, anna, 4);
    await _openMine(t);
    await _tap(t, 'settlement-hand-over-all');
    await _tap(t, 'hand-over-to-${chef.id}');

    expect(_key('hand-over-all-failed'), findsOneWidget);
    expect(find.text('Das ging nicht. Bitte noch einmal ansehen.'),
        findsOneWidget);
    expect(_in('settlement-open', '1 Tisch'), findsOneWidget);
    expect((await ordersOf(t).find('bestellung-table-4'))!.ownerId, anna.id);
    expect(t.takeException(), isNull);
  });

  testWidgets('solange die Einstellungen fehlen, steht der Platzhalter statt '
      '"Bar abzugeben"', (t) async {
    final never = StreamController<RegisterSettings>();
    addTearDown(never.close);
    await pumpApp(
      t,
      const SettlementSheet(staffId: 'x', staffName: 'Anna'),
      overrides: [
        ...await memoryOverrides(),
        settingsStreamProvider.overrideWith((ref) => never.stream),
        sessionProvider.overrideWith(_ChefSession.new),
      ],
    );
    await t.pumpAndSettle();
    expect(_key('settlement-cash-due-loading'), findsOneWidget);
    expect(_key('settlement-cash-due-amount'), findsNothing);

    never.add(const RegisterSettings());
    await t.pumpAndSettle();
    expect(_key('settlement-cash-due-loading'), findsNothing);
    expect(_key('settlement-cash-due-amount'), findsOneWidget);
  });

  testWidgets('Karte "Mitarbeiter heute": "Zusammen" endet mit den Beträgen',
      (t) async {
    await pumpRestaurant(t);
    final anna = await staffOf(t);
    await _cash(t, 'a1', anna);
    await _login(t, '4711');
    await containerOf(t).read(dayRepositoryProvider).setOpeningFloat(15000);
    await openClose(t);
    await t.ensureVisible(_key('close-staff-card'));
    await t.pumpAndSettle();
    final head = t.getRect(
      find.descendant(
        of: _key('close-staff-card'),
        matching: find.text('Zusammen'),
      ),
    );
    final amount = t.getRect(_key('close-staff-total-${anna.id}'));
    expect(head.right, closeTo(amount.right, 0.5));
  });

  for (final (size, scale) in [
    (const Size(1280, 800), 1.0),
    (const Size(1024, 600), 1.3),
    (const Size(1600, 1000), 1.0),
  ]) {
    testWidgets('Bons: der Kopf springt beim Wechsel der Reiter nicht, die '
        'Taste steht in beiden ($size, $scale)', (t) async {
      await pumpRestaurant(t, size: size, textScale: scale);
      await t.tap(_key('tab-Bons'));
      await t.pumpAndSettle();
      final tabs = t.getTopLeft(_key('bons-tab-receipts'));
      final button = t.getRect(_key('bons-my-settlement'));
      // Nicht an der Linie unter der Kopfleiste (60 dp).
      expect(button.top, greaterThanOrEqualTo(60 + 4));

      await _tap(t, 'bons-tab-orders');
      expect(t.getTopLeft(_key('bons-tab-receipts')), tabs);
      expect(t.getRect(_key('bons-my-settlement')), button);

      await _tap(t, 'bons-tab-receipts');
      expect(t.getTopLeft(_key('bons-tab-receipts')), tabs);
      expect(t.getRect(_key('bons-my-settlement')), button);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('Bons bei 1600 x 1000: die Taste steht in der Zeile, der Tag '
      'ist nicht gekürzt', (t) async {
    await pumpRestaurant(t, size: const Size(1600, 1000));
    await t.tap(_key('tab-Bons'));
    await t.pumpAndSettle();
    final day = _key('bons-day');
    expect(t.renderObject<RenderParagraph>(day).didExceedMaxLines, isFalse);
    expect(
      t.getRect(_key('bons-my-settlement')).center.dy,
      closeTo(t.getRect(day).center.dy, 40),
    );
    expect(t.getRect(_key('bons-tab-receipts')).bottom,
        lessThan(t.getRect(_key('bons-my-settlement')).bottom + 40));
  });
}
