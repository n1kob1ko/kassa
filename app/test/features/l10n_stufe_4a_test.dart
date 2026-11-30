// Stufe 4a, Task 12 (Spec 3 "Fünf Sprachen"): jeder neue Bildschirm und jedes
// neue Blatt der Stufe (Karte "Mitarbeiter", Blatt "Übergeben", "Mehr" mit der
// neuen Zeile, Übersicht mit Filter und mit dem Hinweis "gehört", Blatt
// "Abrechnung" in allen Zuständen, Karte "Mitarbeiter heute", "Bons" mit der
// Taste) in allen fünf Sprachen, hell und dunkel, auf 1280 × 800 mit Schrift
// 1,0 und auf 1024 × 600 mit Schrift 1,3. Geprüft wird jedes Bild wie in
// `l10n_stufe_3b_test.dart` (`support/l10n_check.dart`): nichts läuft über,
// kein Text ist abgeschnitten, keine Tippfläche unter 48 dp, Arabisch liest
// von rechts nach links, Beträge von links nach rechts, kein deutscher Text
// bleibt stehen. Namen von Personen sind Daten und keine Texte der App. Dazu:
// Namen in Sätzen und Meldungen stehen in Arabisch als eigener Abschnitt.
// Es entstehen keine Bilder.

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/core/money.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/devices/printer.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/domain/table_access.dart';
import 'package:kassa/features/login/session.dart';
import 'package:kassa/features/bons/bons_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../support/close_pump.dart';
import '../support/demo_fixtures.dart';
import '../support/kassa_pump.dart';
import '../support/l10n_check.dart';
import '../support/orders.dart';
import '../support/pump.dart' show memoryOverrides, printerOf;
import '../support/sales.dart' show cartCard;
import '../support/settings_pump.dart';

/// Die Größen, Helligkeiten und Schriftgrößen, die jede Sprache durchläuft.
const _looks = [
  (Size(1280, 800), Brightness.light, 1.0),
  (Size(1280, 800), Brightness.dark, 1.0),
  (Size(1024, 600), Brightness.light, 1.3),
  (Size(1024, 600), Brightness.dark, 1.3),
];

/// Ein langer Name einer Person (Daten, kein Text der App).
const _longName = 'Maximilian Alexander Hochleitner-Berger';

/// Namen von Personen: in jeder Sprache so, wie sie eingegeben sind.
const _names = {'Anna', 'Chef', _longName};

Finder _k(String key) => find.byKey(Key(key));

String _textOfKey(WidgetTester t, String key) => t.widget<Text>(_k(key)).data!;

Future<void> _tap(WidgetTester t, String key) async {
  final f = _k(key);
  expect(f, findsOneWidget, reason: key);
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> _show(WidgetTester t, String key) async {
  final f = _k(key);
  expect(f, findsOneWidget, reason: key);
  await t.ensureVisible(f);
  await t.pumpAndSettle();
}

Future<void> _login(WidgetTester t, String pin) async {
  expect(await containerOf(t).read(sessionProvider.notifier).login(pin), true);
  await t.pumpAndSettle();
}

/// Eine zweite Person mit langem Namen.
Future<Staff> _longStaff(WidgetTester t, {StaffRole? role}) => containerOf(t)
    .read(staffRepositoryProvider)
    .create(name: _longName, pin: '3333', role: role ?? StaffRole.chef);

/// Eine Bestellung von [staff] an [kind] [number] (Cola und Teigtaschen).
Future<Order> _order(
  WidgetTester t,
  Staff staff,
  int number, {
  OrderKind kind = OrderKind.table,
}) async {
  final placed = await ordersOf(t).placeRound(
    orderId: 'bestellung-${kind.name}-$number',
    kind: kind,
    number: number,
    roundId: 'runde-${kind.name}-$number',
    lines: const Cart.empty().add(cola).add(teigtaschen),
    staff: staff,
    kitchenOn: false,
    kitchenSkipCategories: const {},
  );
  await t.pumpAndSettle();
  return placed.order;
}

Future<void> _cash(WidgetTester t, String id, Staff staff) async {
  final cart = const Cart.empty().add(cola);
  await containerOf(t)
      .read(receiptRepositoryProvider)
      .finalizeCashSale(
        saleId: id,
        cart: cart,
        givenCents: cart.totalCents,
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

// ---------------------------------------------------------------------------
// Die Bildschirme, jeder mit seinem eigenen Aufbau.

const _screensStaffCard = [
  'Karte Mitarbeiter',
  'Karte Mitarbeiter mit Wahl und Schaltern',
];

/// Einstellungen: die Karte "Mitarbeiter" mit den Vorgaben und mit allen
/// Wahlen auf der anderen Seite.
Future<void> _tourStaffCard(
  WidgetTester t,
  AppLanguage language,
  Size size,
  Brightness brightness,
  double scale,
  Look look,
) async {
  await pumpSettings(t, size: size, brightness: brightness, textScale: scale);
  await setSettings(
    t,
    (s) => s.copyWith(
      registerKind: RegisterKind.restaurant,
      tableCount: 12,
      language: language,
    ),
  );
  await _show(t, 'staff-card');
  await look('Karte Mitarbeiter', _k('staff-card'));
  await _tap(t, 'staff-access-own');
  await _tap(t, 'staff-logout-after-order');
  await _tap(t, 'staff-tip-payout');
  await _show(t, 'staff-card');
  await look('Karte Mitarbeiter mit Wahl und Schaltern', _k('staff-card'));
}

const _screensHandOver = [
  'Mehr mit der Zeile Tisch übergeben',
  'Blatt Tisch übergeben',
  'Blatt Tisch übergeben mit Hinweis',
  'Meldung Tisch übergeben',
  'Mehr mit der Zeile Bestellung übergeben',
  'Blatt Bestellung übergeben',
];

/// "Mehr", das Blatt "Übergeben" (mit dem langen Namen), der Hinweis bei einer
/// gesperrten Bestellung und die Meldung nach dem Übergeben.
Future<void> _tourHandOver(
  WidgetTester t,
  AppLanguage language,
  Size size,
  Brightness brightness,
  double scale,
  Look look,
) async {
  await pumpKassa(
    t,
    overrides: await memoryOverrides(
      clock: FixedClock(DateTime(2026, 11, 17, 18, 42)),
    ),
    size: size,
    brightness: brightness,
    textScale: scale,
    pin: '4711',
  );
  await setSettings(
    t,
    (s) => s.copyWith(
      registerKind: RegisterKind.restaurant,
      tableCount: 12,
      language: language,
    ),
  );
  final chef = await staffOf(t, '4711');
  final anna = await staffOf(t);
  final ben = await _longStaff(t);
  await _order(t, chef, 5);
  await _order(t, chef, 2, kind: OrderKind.counter);

  await _tap(t, 'table-tile-5');
  await _tap(t, 'order-more');
  await look('Mehr mit der Zeile Tisch übergeben', _k('order-more-sheet'));
  await _tap(t, 'order-more-hand-over');
  expect(_k('hand-over-to-${anna.id}'), findsOneWidget);
  expect(_k('hand-over-to-${ben.id}'), findsOneWidget);
  await look('Blatt Tisch übergeben', _k('hand-over-sheet'));

  // Inzwischen gesperrt: das Übergeben geht nicht, der Hinweis steht da.
  final db = containerOf(t).read(databaseProvider);
  await db.customStatement(
    "UPDATE orders SET locked_by_payment_id = 'zahlung' "
    "WHERE id = 'bestellung-table-5'",
  );
  await _tap(t, 'hand-over-to-${anna.id}');
  expect(_k('hand-over-failed'), findsOneWidget);
  await look('Blatt Tisch übergeben mit Hinweis', _k('hand-over-sheet'));
  await db.customStatement(
    "UPDATE orders SET locked_by_payment_id = NULL "
    "WHERE id = 'bestellung-table-5'",
  );
  await _tap(t, 'hand-over-to-${ben.id}');
  expect(_k('hand-over-toast'), findsOneWidget);
  await look('Meldung Tisch übergeben', _k('hand-over-toast'));

  // An der Theke heißt es "Bestellung übergeben".
  await _tap(t, 'counter-tile-2');
  await _tap(t, 'order-more');
  await look(
    'Mehr mit der Zeile Bestellung übergeben',
    _k('order-more-sheet'),
  );
  await _tap(t, 'order-more-hand-over');
  await look('Blatt Bestellung übergeben', _k('hand-over-sheet'));
}

const _screensTables = [
  'Übersicht mit Filter',
  'Übersicht mit Filter Meine',
  'Hinweis gehört',
  'Kachel mit langem Namen',
];

/// Die Übersicht mit dem Filter und dem Hinweis "gehört" (nur wer zuständig
/// ist darf öffnen), angemeldet als Anna.
Future<void> _tourTables(
  WidgetTester t,
  AppLanguage language,
  Size size,
  Brightness brightness,
  double scale,
  Look look,
) async {
  await pumpRestaurant(t, size: size, brightness: brightness, textScale: scale);
  await setSettings(
    t,
    (s) => s.copyWith(language: language, tableAccess: TableAccess.own),
  );
  final anna = await staffOf(t);
  final chef = await staffOf(t, '4711');
  final ben = await _longStaff(t);
  await _order(t, anna, 3);
  await _order(t, chef, 5);
  await _order(t, ben, 6);
  await _show(t, 'tables-filter');
  await look('Übersicht mit Filter', _k('tables-filter'));
  await _tap(t, 'tables-filter-mine');
  await look('Übersicht mit Filter Meine', _k('tables-filter'));
  await _tap(t, 'table-tile-5');
  expect(_k('tables-not-yours'), findsOneWidget);
  await look('Hinweis gehört', _k('tables-not-yours'));
  await t.pump(const Duration(seconds: 3));
  await t.pumpAndSettle();
  await _show(t, 'table-tile-6');
  await look('Kachel mit langem Namen', _k('table-tile-6'));
}

const _screensSettlement = [
  'Blatt Abrechnung lädt',
  'Blatt Abrechnung einfach',
  'Blatt Abrechnung mit Storno, Noch offen und Trinkgeld',
  'Blatt Abrechnung Drucken scheitert',
  'Meldung Abrechnung gedruckt',
  'Blatt Alle übergeben',
  'Meldung Alle übergeben',
];

/// Das Blatt "Abrechnung" von Anna in allen Zuständen: es lädt, einfach, mit
/// Storno, offenen Tischen, Trinkgeld und der Taste "Drucken", der Druck
/// scheitert, danach "Alle übergeben" mit einem gesperrten Tisch.
Future<void> _tourSettlement(
  WidgetTester t,
  AppLanguage language,
  Size size,
  Brightness brightness,
  double scale,
  Look look,
) async {
  await pumpRestaurant(t, size: size, brightness: brightness, textScale: scale);
  await setUpPrinter(t);
  await setSettings(
    t,
    (s) => s.copyWith(language: language, tipPayoutCash: true),
  );
  final anna = await staffOf(t);
  final chef = await staffOf(t, '4711');
  await _cash(t, 'a1', anna);
  await t.tap(_k('tab-Bons'));
  await t.pumpAndSettle();
  await t.tap(_k('bons-my-settlement'));
  await t.pump();
  expect(_k('settlement-loading'), findsOneWidget);
  await look('Blatt Abrechnung lädt', _k('settlement-sheet'));
  await t.pumpAndSettle();
  await look('Blatt Abrechnung einfach', _k('settlement-sheet'));

  await _tap(t, 'settlement-back');
  await _cash(t, 'a2', anna);
  await containerOf(t)
      .read(receiptRepositoryProvider)
      .voidReceipt('a2', staff: chef);
  await _card(t, 'a3', anna, tipCents: 2500);
  await _order(t, anna, 4);
  await _order(t, anna, 7);
  await _tap(t, 'bons-my-settlement');
  expect(_k('settlement-voided'), findsOneWidget);
  expect(_k('settlement-open'), findsOneWidget);
  expect(_k('settlement-tip-owed'), findsOneWidget);
  expect(_k('settlement-print'), findsOneWidget);
  expect(_k('settlement-hand-over-all'), findsOneWidget);
  await look(
    'Blatt Abrechnung mit Storno, Noch offen und Trinkgeld',
    _k('settlement-sheet'),
  );

  printerOf(t).next = const PrintOutcome.failed(PrintProblem.paperOut);
  await _tap(t, 'settlement-print');
  expect(_k('settlement-print-failed'), findsOneWidget);
  await look('Blatt Abrechnung Drucken scheitert', _k('settlement-sheet'));
  printerOf(t).next = const PrintOutcome.ok();
  await _tap(t, 'settlement-print');
  expect(_k('settlement-printed-toast'), findsOneWidget);
  await look('Meldung Abrechnung gedruckt', _k('settlement-printed-toast'));

  // Tisch 7 ist gesperrt: er bleibt bei Anna und die Meldung sagt es.
  await containerOf(t).read(databaseProvider).customStatement(
    "UPDATE orders SET locked_by_payment_id = 'zahlung' "
    "WHERE id = 'bestellung-table-7'",
  );
  await _tap(t, 'settlement-hand-over-all');
  expect(_k('hand-over-all-sheet'), findsOneWidget);
  await look('Blatt Alle übergeben', _k('hand-over-all-sheet'));
  await _tap(t, 'hand-over-to-${chef.id}');
  expect(_k('hand-over-all-toast'), findsOneWidget);
  await look('Meldung Alle übergeben', _k('hand-over-all-toast'));
}

const _screensAllFailed = ['Hinweis Alle übergeben scheitert'];

/// "Alle übergeben" scheitert: der Hinweis steht da.
Future<void> _tourAllFailed(
  WidgetTester t,
  AppLanguage language,
  Size size,
  Brightness brightness,
  double scale,
  Look look,
) async {
  await pumpRestaurant(
    t,
    size: size,
    brightness: brightness,
    textScale: scale,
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
  await setSettings(t, (s) => s.copyWith(language: language));
  final anna = await staffOf(t);
  final chef = await staffOf(t, '4711');
  await _order(t, anna, 4);
  await t.tap(_k('tab-Bons'));
  await t.pumpAndSettle();
  await _tap(t, 'bons-my-settlement');
  await _tap(t, 'settlement-hand-over-all');
  await _tap(t, 'hand-over-to-${chef.id}');
  expect(_k('hand-over-all-failed'), findsOneWidget);
  await look('Hinweis Alle übergeben scheitert', _k('hand-over-all-failed'));
}

const _screensClose = [
  'Karte Mitarbeiter heute',
  'Blatt Abrechnung des Chefs für Anna mit Trinkgeld',
];

/// Der Abschluss des Chefs: die Karte "Mitarbeiter heute" (mit dem langen
/// Namen) und Annas Blatt mit dem Satz, was ihr noch zusteht.
Future<void> _tourClose(
  WidgetTester t,
  AppLanguage language,
  Size size,
  Brightness brightness,
  double scale,
  Look look,
) async {
  await pumpRestaurant(t, size: size, brightness: brightness, textScale: scale);
  await setSettings(
    t,
    (s) => s.copyWith(language: language, tipPayoutCash: true),
  );
  final anna = await staffOf(t);
  final chef = await staffOf(t, '4711');
  final ben = await _longStaff(t, role: StaffRole.staff);
  await _cash(t, 'a1', anna);
  await _card(t, 'a2', anna, tipCents: 2500);
  await _cash(t, 'c1', chef);
  await _cash(t, 'b1', ben);
  await _login(t, '4711');
  await containerOf(t).read(dayRepositoryProvider).setOpeningFloat(15000);
  await openClose(t);
  await _show(t, 'close-staff-card');
  expect(_k('close-staff-${ben.id}'), findsOneWidget);
  await look('Karte Mitarbeiter heute', _k('close-staff-card'));
  await _tap(t, 'close-staff-${anna.id}');
  expect(_k('settlement-tip-owed'), findsOneWidget);
  await look(
    'Blatt Abrechnung des Chefs für Anna mit Trinkgeld',
    _k('settlement-sheet'),
  );
}

const _screensBons = [
  'Bons Reiter Bons mit Taste',
  'Bons Reiter Bestellungen mit Taste',
];

/// "Bons" bei Restaurant: die Taste "Meine Abrechnung" in beiden Reitern.
Future<void> _tourBons(
  WidgetTester t,
  AppLanguage language,
  Size size,
  Brightness brightness,
  double scale,
  Look look,
) async {
  await pumpRestaurant(t, size: size, brightness: brightness, textScale: scale);
  await setSettings(t, (s) => s.copyWith(language: language));
  final anna = await staffOf(t);
  await _cash(t, 'a1', anna);
  await _order(t, anna, 4);
  await t.tap(_k('tab-Bons'));
  await t.pumpAndSettle();
  await look('Bons Reiter Bons mit Taste', find.byType(BonsScreen));
  await _tap(t, 'bons-tab-orders');
  await look('Bons Reiter Bestellungen mit Taste', find.byType(BonsScreen));
}

typedef _Tour =
    Future<void> Function(
      WidgetTester t,
      AppLanguage language,
      Size size,
      Brightness brightness,
      double scale,
      Look look,
    );

void main() {
  final tours = <(String, _Tour, List<String>)>[
    ('Karte Mitarbeiter', _tourStaffCard, _screensStaffCard),
    ('Übergeben und Mehr', _tourHandOver, _screensHandOver),
    ('Übersicht mit Filter und Hinweis', _tourTables, _screensTables),
    ('Blatt Abrechnung', _tourSettlement, _screensSettlement),
    ('Alle übergeben scheitert', _tourAllFailed, _screensAllFailed),
    ('Mitarbeiter heute', _tourClose, _screensClose),
    ('Bons mit der Taste', _tourBons, _screensBons),
  ];
  for (final language in AppLanguage.values) {
    for (final (size, brightness, scale) in _looks) {
      final at =
          '${language.name} ${size.width.toInt()}×${size.height.toInt()} '
          '${brightness.name} ${scale}x';
      for (final (name, tour, expected) in tours) {
        testWidgets('$at: $name ohne Überlauf, Tippflächen ab 48 dp, '
            'Richtung und kein Deutsch', (t) async {
          final handle = t.ensureSemantics();
          try {
            final seen = <String>[];
            await tour(t, language, size, brightness, scale, (
              screen,
              root,
            ) async {
              if (!seen.contains(screen)) seen.add(screen);
              await checkScreen(
                t,
                language,
                at,
                screen,
                root,
                sameAsGerman: _names,
              );
            });
            expect(seen, expected);
          } finally {
            handle.dispose();
          }
        }, timeout: const Timeout(Duration(minutes: 3)));
      }
    }
  }

  // Namen in Sätzen und Meldungen: in Arabisch ein eigener Abschnitt, damit
  // ein lateinischer Name die Satzzeichen nicht verschiebt.
  Future<void> pumpArabic(WidgetTester t, String pin, TableAccess access) async {
    await pumpKassa(
      t,
      overrides: await memoryOverrides(
        clock: FixedClock(DateTime(2026, 11, 17, 18, 42)),
      ),
      pin: pin,
    );
    await setSettings(
      t,
      (s) => s.copyWith(
        registerKind: RegisterKind.restaurant,
        tableCount: 12,
        language: AppLanguage.ar,
        tableAccess: access,
      ),
    );
  }

  testWidgets('Arabisch: Name auf der Taste und in der Meldung nach dem '
      'Übergeben ist ein eigener Abschnitt', (t) async {
    await pumpArabic(t, '4711', TableAccess.all);
    final chef = await staffOf(t, '4711');
    final anna = await staffOf(t);
    await _order(t, chef, 5);
    await _tap(t, 'table-tile-5');
    await _tap(t, 'order-more');
    await _tap(t, 'order-more-hand-over');
    expect(
      find.descendant(
        of: _k('hand-over-to-${anna.id}'),
        matching: find.text('\u2068Anna\u2069'),
      ),
      findsOneWidget,
    );
    await _tap(t, 'hand-over-to-${anna.id}');
    expect(
      find.descendant(
        of: _k('hand-over-toast'),
        matching: find.textContaining('\u2068Anna\u2069'),
      ),
      findsOneWidget,
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('Arabisch: Name im Hinweis "gehört" ist ein eigener Abschnitt',
      (t) async {
    await pumpArabic(t, '1234', TableAccess.own);
    final chef = await staffOf(t, '4711');
    await _order(t, chef, 5);
    await _tap(t, 'table-tile-5');
    expect(
      find.descendant(
        of: _k('tables-not-yours'),
        matching: find.textContaining('\u2068Chef\u2069'),
      ),
      findsOneWidget,
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('Arabisch: der Betrag im Satz, was noch zusteht, steht von links '
      'nach rechts, bei Anna selbst und beim Chef für Anna', (t) async {
    await pumpRestaurant(t);
    await setSettings(
      t,
      (s) => s.copyWith(language: AppLanguage.ar, tipPayoutCash: true),
    );
    final anna = await staffOf(t);
    await _card(t, 'a1', anna, tipCents: 700);
    await t.tap(_k('tab-Bons'));
    await t.pumpAndSettle();
    await _tap(t, 'bons-my-settlement');
    expect(
      _textOfKey(t, 'settlement-tip-owed'),
      contains('\u2066${formatEuro(700)}\u2069'),
    );
    await _tap(t, 'settlement-back');
    await _login(t, '4711');
    await containerOf(t).read(dayRepositoryProvider).setOpeningFloat(15000);
    await openClose(t);
    await _tap(t, 'close-staff-${anna.id}');
    final text = _textOfKey(t, 'settlement-tip-owed');
    expect(text, contains('\u2066${formatEuro(700)}\u2069'));
    expect(text, contains('\u2068Anna\u2069'));
    expect(t.takeException(), isNull);
  });

  testWidgets('Arabisch: Name in der Meldung nach "Alle übergeben" ist ein '
      'eigener Abschnitt', (t) async {
    await pumpRestaurant(t);
    await setSettings(t, (s) => s.copyWith(language: AppLanguage.ar));
    final anna = await staffOf(t);
    final chef = await staffOf(t, '4711');
    for (final n in [3, 4, 5]) {
      await _order(t, anna, n);
    }
    await t.tap(_k('tab-Bons'));
    await t.pumpAndSettle();
    await _tap(t, 'bons-my-settlement');
    await _tap(t, 'settlement-hand-over-all');
    await _tap(t, 'hand-over-to-${chef.id}');
    expect(
      find.descendant(
        of: _k('hand-over-all-toast'),
        matching: find.textContaining('\u2068Chef\u2069'),
      ),
      findsOneWidget,
    );
    expect(t.takeException(), isNull);
  });
}
