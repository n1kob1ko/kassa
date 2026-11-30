// Stufe 3a, Task 11: fünf offene Punkte aus Stufe 2 in Blättern und
// Rückfragen (Spec 5.5, Punkte 1, 2, 4, 5 und 10). Jeder Test war vor der
// Änderung rot.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:kassa/features/login/session.dart';
import 'package:kassa/features/orders/cancel_sheet.dart';
import 'package:kassa/ui/pressable.dart';
import 'package:material_ui/material_ui.dart';

import '../support/bons_pump.dart';
import '../support/cash_pump.dart';
import '../support/demo_fixtures.dart';
import '../support/fake_devices.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';

Finder _key(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.pumpAndSettle();
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

/// Der Tipp einer Taste (`Pressable`) in [key]; `null` heißt gesperrt.
VoidCallback? _onTap(WidgetTester t, String key) => t
    .widget<Pressable>(
      find
          .descendant(of: _key(key), matching: find.byType(Pressable))
          .evaluate()
          .isEmpty
          ? _key(key)
          : find.descendant(of: _key(key), matching: find.byType(Pressable)),
    )
    .onTap;

/// Restaurant mit Tisch 5 (nach [tisch5]) und [draft] unter "Neu"; die
/// Küche ist ein falscher Dienst. Öffnet den Tisch.
Future<Order> _openTable(
  WidgetTester t, {
  Size size = const Size(1280, 800),
  AppLanguage language = AppLanguage.de,
  Cart draft = const Cart.empty(),
  Brightness brightness = Brightness.light,
  double textScale = 1.0,
}) async {
  await pumpKassa(
    t,
    size: size,
    brightness: brightness,
    textScale: textScale,
    overrides: [
      ...await memoryOverrides(
        clock: FixedClock(DateTime(2026, 11, 17, 18, 42)),
      ),
      kitchenServiceProvider.overrideWithValue(FakeKitchenService()),
    ],
  );
  await setSettings(
    t,
    (s) => s.copyWith(
      registerKind: RegisterKind.restaurant,
      tableCount: 12,
      language: language,
      kitchenMode: KitchenMode.receiptPrinter,
    ),
  );
  final anna = await staffOf(t);
  final order = await tisch5(ordersOf(t), staff: anna);
  if (draft.lines.isNotEmpty) {
    await ordersOf(t).saveDraft(
      orderId: tisch5Id,
      kind: OrderKind.table,
      number: 5,
      draft: draft,
      staff: anna,
    );
  }
  await t.pumpAndSettle();
  await _tap(t, 'table-tile-5');
  return order;
}

/// Tippt die bestellte Zeile mit dem Artikel [itemId].
Future<void> _tapLine(WidgetTester t, Order order, String itemId) =>
    _tap(t, 'ordered-line-${lineOfItem(order, itemId).id}');

void main() {
  group('1: kleines Tablet', () {
    /// Das Blatt "Stornieren" auf 1024 x 600 mit dem Grund "Ist aus": alles,
    /// was zum Blatt gehört, steht ohne Rollen da.
    Future<void> check(
      WidgetTester t,
      AppLanguage language, {
      Size size = const Size(1024, 600),
      double textScale = 1.0,
    }) async {
      final order = await _openTable(
        t,
        size: size,
        language: language,
        textScale: textScale,
      );
      await _tapLine(t, order, 'huhn-bowl');
      expect(_key('cancel-sheet'), findsOneWidget);
      await t.tap(_key('cancel-reason-soldOut'));
      await t.pumpAndSettle();
      expect(_key('cancel-sold-out-toggle'), findsOneWidget);

      final sheet = t.getRect(_key('cancel-sheet'));
      final confirm = t.getRect(_key('cancel-confirm'));
      final all = t.getRect(_key('cancel-all-open'));
      final body = Rect.fromLTRB(
        sheet.left,
        sheet.top,
        sheet.right,
        confirm.top,
      );
      final shown = [
        'cancel-reason-wrongEntry',
        'cancel-reason-guestDeclined',
        'cancel-reason-soldOut',
        'cancel-reason-complaint',
        'cancel-sold-out-toggle',
        'cancel-all-open',
      ];
      for (final key in shown) {
        final r = t.getRect(_key(key));
        expect(
          body.inflate(0.5).contains(r.topLeft) &&
              body.inflate(0.5).contains(r.bottomRight),
          isTrue,
          reason: '${language.name}: $key steht nicht ganz im Blatt ($r)',
        );
      }
      expect(all.bottom, lessThanOrEqualTo(confirm.top));
      // Nichts zum Rollen.
      for (final e in find
          .descendant(of: _key('cancel-sheet'), matching: find.byType(Scrollable))
          .evaluate()) {
        final position = ((e as StatefulElement).state as ScrollableState)
            .position;
        expect(
          position.maxScrollExtent,
          0,
          reason: '${language.name}: das Blatt rollt',
        );
      }
      // Keine Tippfläche unter 48 dp.
      for (final key in [
        'cancel-minus',
        'cancel-plus',
        ...shown,
        'cancel-confirm',
        'cancel-back',
      ]) {
        final s = t.getSize(_key(key));
        expect(s.height, greaterThanOrEqualTo(48), reason: '$key: $s');
        expect(s.width, greaterThanOrEqualTo(48), reason: '$key: $s');
      }
      // Tippbar ohne Rollen und ohne ensureVisible.
      await t.tap(_key('cancel-all-open'), warnIfMissed: false);
      await t.pumpAndSettle();
      expect(_key('cancel-all-confirm'), findsOneWidget);
      expect(t.takeException(), isNull);
    }

    testWidgets('1: 1024 x 600, Blatt "Stornieren": "Alles Offene stornieren" '
        'ist ohne Rollen sichtbar und tippbar, hell und Arabisch', (t) async {
      await check(t, AppLanguage.de);
      await check(t, AppLanguage.ar);
    });

    // Bei 1280 x 720 und Schrift 1,3 ist das Blatt 660 dp hoch: ohne
    // Zusammenrücken lag die Taste halb hinter "Stornieren".
    testWidgets('1: 1280 x 720, Schrift 1,3, Blatt "Stornieren": "Alles '
        'Offene stornieren" ist ohne Rollen sichtbar und tippbar, hell und '
        'Arabisch', (t) async {
      for (final language in [AppLanguage.de, AppLanguage.ar]) {
        await check(
          t,
          language,
          size: const Size(1280, 720),
          textScale: 1.3,
        );
      }
    });
  });

  testWidgets('2: Rückfrage nennt "1 × Cola" aus "Neu"; ohne Zeilen in "Neu" '
      'kein Satz dazu', (t) async {
    final order = await _openTable(
      t,
      draft: const Cart.empty().add(cola).add(teigtaschen).add(teigtaschen),
    );
    await _tapLine(t, order, 'huhn-bowl');
    await _tap(t, 'cancel-all-open');
    final question = textOf(
      t,
      const Key('cancel-all-question'),
    ).replaceAll('\u00A0', ' ');
    expect(question, contains('Alle 4 offenen Stück stornieren?'));
    expect(
      question,
      contains(
        'Dazu fallen 2 Zeilen unter Neu weg: 1 × Cola 0,33 l, '
        '2 × Teigtaschen.',
      ),
    );
    await _tap(t, 'cancel-all-back');
    await _tap(t, 'cancel-back');
  });

  testWidgets('2: ohne Zeilen in "Neu" kein Satz dazu', (t) async {
    final order = await _openTable(t);
    await _tapLine(t, order, 'huhn-bowl');
    await _tap(t, 'cancel-all-open');
    final question = textOf(
      t,
      const Key('cancel-all-question'),
    ).replaceAll('\u00A0', ' ');
    expect(question, contains('Alle 4 offenen Stück stornieren?'));
    expect(question, isNot(contains('Neu')));
    expect(question, isNot(contains('fallen')));
  });

  group('4: "Ja, stornieren" wartet auf den Satz zur Bestellung', () {
    testWidgets('4: "Ja, stornieren" gesperrt, solange placeAfterVoid lädt; '
        'danach frei; Ladefehler: frei', (t) async {
      late _SlowPlace orders;
      await pumpKassa(
        t,
        overrides: [
          ...await memoryOverrides(
            clock: FixedClock(DateTime(2026, 11, 17, 18, 42)),
          ),
          kitchenServiceProvider.overrideWithValue(FakeKitchenService()),
          orderRepositoryProvider.overrideWith(
            (ref) => orders = _SlowPlace(
              ref.watch(databaseProvider),
              ref.watch(clockProvider),
              ref.watch(dayRepositoryProvider),
            ),
          ),
        ],
      );
      await setUpPrinter(t);
      await setSettings(
        t,
        (s) => s.copyWith(
          registerKind: RegisterKind.restaurant,
          tableCount: 12,
          kitchenMode: KitchenMode.receiptPrinter,
        ),
      );
      final staff = await staffOf(t);
      final order = await tisch5(ordersOf(t), staff: staff);
      final bill = billOf(order, {'teigtaschen': 1});
      final bon = await containerOf(t)
          .read(receiptRepositoryProvider)
          .finalizeCashSale(
            saleId: 'bon-test',
            cart: bill,
            givenCents: bill.totalCents,
            staff: staff,
          );
      await t.pumpAndSettle();
      await t.tap(_key('tab-Bons'));
      await t.pumpAndSettle();
      await openReceipt(t, bon.number);

      // Der Satz lädt noch.
      orders.gate = Completer<void>();
      await _tap(t, 'void-receipt');
      expect(_key('confirm-void'), findsOneWidget);
      expect(_onTap(t, 'confirm-void'), isNull);
      await t.tap(_key('confirm-void'), warnIfMissed: false);
      await t.pumpAndSettle();
      expect(_key('confirm-void'), findsOneWidget, reason: 'nichts storniert');
      expect(_key('void-reopens-hint'), findsNothing);

      // Geladen: frei, der Satz steht da.
      orders.gate!.complete();
      await t.pumpAndSettle();
      expect(_onTap(t, 'confirm-void'), isNotNull);
      expect(_key('void-reopens-hint'), findsOneWidget);

      // Zurück, und noch einmal: das Laden scheitert. Die Taste geht, der
      // Satz fehlt.
      await _tap(t, 'cancel-void');
      orders.gate = Completer<void>();
      await _tap(t, 'void-receipt');
      expect(_onTap(t, 'confirm-void'), isNull);
      orders.gate!.completeError(StateError('Lesen scheitert'));
      await t.pumpAndSettle();
      expect(_onTap(t, 'confirm-void'), isNotNull);
      expect(_key('void-reopens-hint'), findsNothing);
      expect(t.takeException(), isNull);
    });
  });

  testWidgets('5: unklare Kartenzahlung mit leerem orderName am Bon: Blatt '
      'zeigt "Tisch 5"', (t) async {
    await pumpKassa(
      t,
      overrides: [
        ...await memoryOverrides(
          clock: FixedClock(DateTime(2026, 11, 17, 18, 42)),
        ),
        kitchenServiceProvider.overrideWithValue(FakeKitchenService()),
      ],
    );
    await setSettings(
      t,
      (s) => s.copyWith(registerKind: RegisterKind.restaurant, tableCount: 12),
    );
    final staff = await staffOf(t);
    final order = await tisch5(ordersOf(t), staff: staff);
    // Der Bon trägt keinen Namen der Bestellung.
    final bill = Cart.forOrder(CartOrderRef(orderId: order.id, name: ''), [
      for (final l in order.openLines) (line: l, quantity: l.openQuantity),
    ]);
    await containerOf(t)
        .read(cardPaymentRepositoryProvider)
        .begin(
          paymentId: 'karte-leer',
          cart: bill,
          staff: staff,
          orderId: order.id,
        );
    // Das erste Bild des Blatts: die Bestellung ist noch nicht gelesen.
    for (var i = 0; i < 50 && _key('unclear-card').evaluate().isEmpty; i++) {
      await t.pump();
    }
    expect(_key('unclear-card'), findsOneWidget);
    if (_key('unclear-order').evaluate().isNotEmpty) {
      expect(textOf(t, const Key('unclear-order')).trim(), isNotEmpty);
    }
    await t.pumpAndSettle();
    expect(textOf(t, const Key('unclear-order')), 'Tisch 5');

    // Auch im Satz der Rückfrage steht der Name.
    await _tap(t, 'unclear-not-paid');
    expect(
      textOf(t, const Key('unclear-effect')),
      contains('Tisch 5 bleibt offen'),
    );
    expect(t.takeException(), isNull);
  });

  group('10: Einstellungen laden noch', () {
    testWidgets('10: Einstellungen laden noch: "Stornieren" gesperrt; geladen '
        'mit "Alle": frei', (t) async {
      final overrides = await memoryOverrides(
        clock: FixedClock(DateTime(2026, 11, 17, 18, 42)),
      );
      late Order order;
      final c = ProviderContainer(overrides: overrides);
      try {
        order = await tisch5(
          c.read(orderRepositoryProvider),
          staff: (await c.read(staffRepositoryProvider).findByPin('1234'))!,
        );
      } finally {
        c.dispose();
      }
      final settings = StreamController<RegisterSettings>();
      addTearDown(settings.close);
      var done = 0;
      await pumpApp(
        t,
        CancelSheet(
          order: order,
          line: lineOfItem(order, 'cola'),
          onDone: () => done++,
          onBack: () {},
        ),
        overrides: [
          ...overrides,
          kitchenServiceProvider.overrideWithValue(FakeKitchenService()),
          settingsStreamProvider.overrideWith((ref) => settings.stream),
        ],
      );
      final container = ProviderScope.containerOf(
        t.element(find.byType(CancelSheet)),
      );
      await container.read(sessionProvider.notifier).login('1234');
      await t.pumpAndSettle();

      // Die Einstellungen sind noch nicht da.
      expect(_key('cancel-sheet'), findsOneWidget);
      await t.tap(_key('cancel-reason-wrongEntry'));
      await t.pumpAndSettle();
      expect(_onTap(t, 'cancel-confirm'), isNull);
      await t.tap(_key('cancel-confirm'), warnIfMissed: false);
      await t.pumpAndSettle();
      expect(done, 0);
      expect(
        (await container
                .read(orderRepositoryProvider)
                .find(order.id))!
            .lines
            .fold(0, (s, l) => s + l.cancelledQuantity),
        0,
      );

      // Dasselbe bei "Alles Offene stornieren".
      await t.tap(_key('cancel-all-open'), warnIfMissed: false);
      await t.pumpAndSettle();
      expect(_onTap(t, 'cancel-all-confirm'), isNull);
      await t.tap(_key('cancel-all-back'), warnIfMissed: false);
      await t.pumpAndSettle();

      // Geladen, alle dürfen stornieren: frei.
      settings.add(const RegisterSettings());
      await t.pumpAndSettle();
      expect(_key('cancel-chef-only'), findsNothing);
      expect(_onTap(t, 'cancel-confirm'), isNotNull);
      await t.tap(_key('cancel-confirm'));
      await t.pumpAndSettle();
      expect(done, 1);
    });
  });
}

/// Bestellungen, deren [placeAfterVoid] auf [gate] wartet (und mit dessen
/// Fehler scheitert).
class _SlowPlace extends OrderRepository {
  _SlowPlace(super.db, super.clock, super.days);

  Completer<void>? gate;

  @override
  Future<({OrderKind kind, int number, bool toCounter})?> placeAfterVoid(
    String receiptId,
  ) async {
    await gate?.future;
    return super.placeAfterVoid(receiptId);
  }
}
