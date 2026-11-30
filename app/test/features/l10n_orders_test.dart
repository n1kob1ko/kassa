// Stufe 2, Task 20 (Spec 7 "Bedienung"): jeder neue Bildschirm der
// Bestellungen in allen fünf Sprachen, hell und dunkel, mit Textgröße 1,0
// und 1,3, auf 1280 × 800 und 1024 × 600. Geprüft wird jedes Bild: nichts
// läuft über, kein Text ist abgeschnitten, keine Tippfläche unter 48 dp, in
// Arabisch liest der Bildschirm von rechts nach links und Beträge stehen von
// links nach rechts, und kein deutscher Text der Kassa bleibt in einer
// anderen Sprache stehen. Es entstehen keine Bilder.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/bons/bons_screen.dart';
import 'package:kassa/features/kassa/kassa_screen.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:kassa/features/orders/tables_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../support/demo_fixtures.dart';
import '../support/fake_devices.dart';
import '../support/kassa_pump.dart';
import '../support/l10n_check.dart';
import '../support/orders.dart';
import '../support/pump.dart';

const _sizes = [Size(1280, 800), Size(1024, 600)];
const _scales = [1.0, 1.3];

/// Ein Betrag wie "24,70 €" oder "−3,15 €" (dasselbe Muster wie in
/// `checkScreen`).
final _amount = RegExp(r'[−-]?[0-9][0-9.]*,[0-9]{2} €');

Future<void> _tap(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  expect(f, findsOneWidget, reason: key);
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> _show(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  expect(f, findsOneWidget, reason: key);
  await t.ensureVisible(f);
  await t.pumpAndSettle();
}

/// Restaurant mit 12 Tischen, Küche am Bondrucker (Getränke nicht), der Chef
/// angemeldet, in [language]. Ein Abend: Theke 1 bestellt und bezahlt (ein
/// Bon mit "Theke 1"; ihr Küchenbon ist gescheitert, darum steht oben in der
/// Übersicht "Küchenbon fehlt"), Tisch 2 und Tisch 7 besetzt (an Tisch 7
/// eine Cola vor der Rechnung storniert), Tisch 5 mit zwei Runden.
Future<Order> _evening(
  WidgetTester t, {
  required AppLanguage language,
  required Size size,
  required Brightness brightness,
  required double textScale,
}) async {
  final clock = FixedClock(DateTime(2026, 11, 17, 18, 20));
  await pumpKassa(
    t,
    overrides: [
      ...await memoryOverrides(clock: clock),
      kitchenServiceProvider.overrideWithValue(FakeKitchenService()),
    ],
    size: size,
    brightness: brightness,
    textScale: textScale,
    pin: '4711',
  );
  await setSettings(
    t,
    (s) => s.copyWith(
      registerKind: RegisterKind.restaurant,
      tableCount: 12,
      language: language,
      kitchenMode: KitchenMode.receiptPrinter,
      kitchenSkipCategories: {cola.categoryId},
    ),
  );
  final orders = ordersOf(t);
  final staff = await staffOf(t, '4711');
  final counterPlaced = await orders.placeRound(
    orderId: 'theke-1',
    kind: OrderKind.counter,
    number: 1,
    roundId: 'theke-1-runde-1',
    lines: const Cart.empty().add(teigtaschen).add(cola),
    staff: staff,
    kitchenOn: true,
    kitchenSkipCategories: {cola.categoryId},
  );
  final counter = counterPlaced.order;
  await containerOf(t)
      .read(kitchenSlipRepositoryProvider)
      .setState(counterPlaced.slip!.id, KitchenSlipState.failed);
  final bill = billOf(counter);
  await containerOf(t)
      .read(receiptRepositoryProvider)
      .finalizeCashSale(
        saleId: 'bon-theke-1',
        cart: bill,
        givenCents: bill.totalCents,
        staff: staff,
      );
  clock.value = DateTime(2026, 11, 17, 18, 42);
  final seven = await tableOrder(orders, number: 7, staff: staff);
  await cancelOne(orders, seven, cola.id, staff: staff);
  await tableOrder(orders, number: 2, staff: staff);
  await orders.placeRound(
    orderId: tisch5Id,
    kind: OrderKind.table,
    number: 5,
    roundId: 'r1',
    lines: const Cart.empty()
        .add(cola)
        .add(cola)
        .add(huhnBowl, options: [xxl, nudeln]),
    staff: staff,
    kitchenOn: true,
    kitchenSkipCategories: {cola.categoryId},
  );
  clock.value = DateTime(2026, 11, 17, 19, 5);
  final placed = await orders.placeRound(
    orderId: tisch5Id,
    kind: OrderKind.table,
    number: 5,
    roundId: 'r2',
    lines: const Cart.empty().add(teigtaschen).add(teigtaschen),
    staff: staff,
    kitchenOn: true,
    kitchenSkipCategories: {cola.categoryId},
  );
  final slips = containerOf(t).read(kitchenSlipRepositoryProvider);
  for (final id in [tisch5Id, seven.id, 'bestellung-tisch-2']) {
    for (final s in await slips.forOrder(id)) {
      await slips.setState(s.id, KitchenSlipState.printed);
    }
  }
  clock.value = DateTime(2026, 11, 17, 19, 40);
  await t.pumpAndSettle();
  return placed.order;
}

/// Der Bildschirm (oder das Blatt) mit [key].
Finder _k(String key) => find.byKey(Key(key));

/// Geht durch jeden neuen Bildschirm und gibt jedes Bild an [look].
Future<void> _tour(WidgetTester t, Order tisch5, Look look) async {
  // Mit dem Hinweis "Küchenbon fehlt" der beendeten Bestellung Theke 1.
  expect(_k('kitchen-missing'), findsOneWidget);
  await look('Übersicht', find.byType(TablesScreen));

  await _tap(t, 'table-tile-5');
  // Die Bestellung kommt über einen Strom (autoDispose).
  await t.pump();
  await t.pumpAndSettle();
  await look('Bestellung', _k('order-panel'));

  await _tap(t, 'ordered-line-${lineOfItem(tisch5, 'huhn-bowl').id}');
  await look('Stornieren', _k('cancel-sheet'));
  await _tap(t, 'cancel-reason-guestDeclined');
  await look('Stornieren mit Grund', _k('cancel-sheet'));
  await _tap(t, 'cancel-all-open');
  await look('Stornieren alles Offene', _k('cancel-sheet'));
  await _tap(t, 'cancel-all-back');
  await _tap(t, 'cancel-back');
  expect(_k('cancel-sheet'), findsNothing);

  await _tap(t, 'order-more');
  await look('Mehr', _k('order-more-sheet'));
  await _tap(t, 'order-more-move');
  await look('Tisch wechseln', _k('move-table-sheet'));
  await _tap(t, 'move-table-back');
  if (_k('order-more-back').evaluate().isNotEmpty) {
    await _tap(t, 'order-more-back');
  }
  expect(_k('move-table-sheet'), findsNothing);

  // Getrennt: 1 Cola und 1 Teigtaschen bar, dann der Rest über "Alles".
  await _tap(t, 'pay-order');
  await look('Wahl', _k('pay-choice'));
  await _tap(t, 'pay-split');
  await look('Getrennt leer', _k('split-screen'));
  await _tap(t, 'split-table-${lineOfItem(tisch5, 'cola').id}');
  await _tap(t, 'split-table-${lineOfItem(tisch5, 'teigtaschen').id}');
  await look('Getrennt', _k('split-screen'));
  await _tap(t, 'split-continue');
  await look('Zahl-Ansicht getrennt', find.byType(KassaScreen));
  await _tap(t, 'pay-cash');
  await _tap(t, 'finish-sale');
  expect(_k('next-bill'), findsOneWidget);
  await look('Verkauf fertig, Nächste Rechnung', find.byType(KassaScreen));
  await _tap(t, 'next-bill');
  await _tap(t, 'split-back');
  if (_k('pay-choice-back').evaluate().isNotEmpty) {
    await _tap(t, 'pay-choice-back');
  }
  await _tap(t, 'pay-order');
  await _tap(t, 'pay-all');
  await look('Zahl-Ansicht', find.byType(KassaScreen));
  await _tap(t, 'pay-cash');
  await _tap(t, 'finish-sale');
  expect(_k('order-done'), findsOneWidget);
  await look('Verkauf fertig, Fertig', find.byType(KassaScreen));
  await _tap(t, 'order-done');
  expect(find.byType(TablesScreen), findsOneWidget);

  await _tap(t, 'tab-Bons');
  await look('Bons mit Bestellung', find.byType(BonsScreen));
  await _tap(t, 'bons-tab-orders');
  await look('Reiter Bestellungen', find.byType(BonsScreen));
  await _tap(t, 'order-row-$tisch5Id');
  await look('Protokoll', find.byType(BonsScreen));

  await _tap(t, 'tab-Abschluss');
  await _show(t, 'close-open-orders');
  await look('Abschluss offene Bestellungen', _k('close-open-orders'));
  await _show(t, 'close-open-orders-hint');
  await look('Abschluss Satz', _k('close-open-orders-hint'));
  await _show(t, 'close-cancelled-before');
  await look('Abschluss storniert', _k('close-cancelled-before'));

  await _tap(t, 'settings');
  await _show(t, 'register-kind-section');
  await look('Einstellungen Art der Kassa', _k('register-kind-section'));
  await _show(t, 'tables-section');
  await look('Einstellungen Tische', _k('tables-section'));
}

/// Alle Bilder der Tour, in dieser Reihenfolge.
const _screens = [
  'Übersicht',
  'Bestellung',
  'Stornieren',
  'Stornieren mit Grund',
  'Stornieren alles Offene',
  'Mehr',
  'Tisch wechseln',
  'Wahl',
  'Getrennt leer',
  'Getrennt',
  'Zahl-Ansicht getrennt',
  'Verkauf fertig, Nächste Rechnung',
  'Zahl-Ansicht',
  'Verkauf fertig, Fertig',
  'Bons mit Bestellung',
  'Reiter Bestellungen',
  'Protokoll',
  'Abschluss offene Bestellungen',
  'Abschluss Satz',
  'Abschluss storniert',
  'Einstellungen Art der Kassa',
  'Einstellungen Tische',
];

/// Die Bilder der Tour, auf denen ein Betrag steht (12 von 22). Die anderen
/// 10 zeigen keinen:
/// - "Stornieren", "Stornieren mit Grund", "Stornieren alles Offene": Menge,
///   Grund und Rückfrage, keine Preise;
/// - "Mehr" und "Tisch wechseln": nur Tasten und Tischnamen;
/// - "Verkauf fertig, Nächste Rechnung" und "Verkauf fertig, Fertig": bezahlt
///   mit dem passenden Betrag, also kein Rückgeld und keine Summe;
/// - "Abschluss Satz": nur der Satz "bleibt offen und steht morgen wieder da";
/// - "Einstellungen Art der Kassa" und "Einstellungen Tische": Schalter und
///   Zahl der Tische, kein Geld.
/// Jeden dieser 10 hat ein Lauf geprüft: kein Betrag gefunden.
const _screensWithAmounts = [
  'Übersicht',
  'Bestellung',
  'Wahl',
  'Getrennt leer',
  'Getrennt',
  'Zahl-Ansicht getrennt',
  'Zahl-Ansicht',
  'Bons mit Bestellung',
  'Reiter Bestellungen',
  'Protokoll',
  'Abschluss offene Bestellungen',
  'Abschluss storniert',
];

/// Jeder Betrag wie "24,70 €" in den Texten von [root] (deren Mitte in
/// [root] liegt, wie in `checkScreen`).
List<String> _amountsIn(WidgetTester t, Finder root) {
  final area = t.getRect(root.first);
  final found = <String>[];
  for (final element in find.byType(RichText).evaluate()) {
    final box = element.renderObject;
    if (box is! RenderParagraph || !box.attached || !box.hasSize) continue;
    if (box.size.isEmpty) continue;
    final rect = MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
    if (!area.contains(rect.center)) continue;
    for (final m in _amount.allMatches(box.text.toPlainText())) {
      found.add(m[0]!);
    }
  }
  return found;
}

void main() {
  test('build/l10n_untranslated.json ist leer', () {
    final file = File('build/l10n_untranslated.json');
    if (!file.existsSync()) return;
    expect(jsonDecode(file.readAsStringSync()), isEmpty);
  });

  for (final language in AppLanguage.values) {
    for (final size in _sizes) {
      for (final brightness in Brightness.values) {
        for (final scale in _scales) {
          final at =
              '${language.name} ${size.width.toInt()}×${size.height.toInt()} '
              '${brightness.name} ${scale}x';
          testWidgets('$at: jeder Bildschirm der Bestellungen ohne Überlauf, '
              'Tippflächen ab 48 dp, Richtung und kein Deutsch', (t) async {
            final handle = t.ensureSemantics();
            final tisch5 = await _evening(
              t,
              language: language,
              size: size,
              brightness: brightness,
              textScale: scale,
            );
            final seen = <String>[];
            await _tour(t, tisch5, (screen, root) async {
              seen.add(screen);
              await checkScreen(t, language, at, screen, root);
            });
            expect(seen, _screens);
            handle.dispose();
          });
        }
      }
    }
  }

  // Die Prüfung der Richtung von Beträgen in `checkScreen` schweigt, wenn sie
  // nirgends einen Betrag findet (etwa weil das Format sich ändert). Darum
  // muss hier in jedem Bild, das einen Betrag zeigt, mindestens einer gefunden
  // werden, in Arabisch, in allen Größen, hell und dunkel.
  testWidgets('Arabisch: in jedem Bild mit Betrag wird mindestens ein Betrag '
      'gefunden', (t) async {
    final handle = t.ensureSemantics();
    for (final size in _sizes) {
      for (final brightness in Brightness.values) {
        for (final scale in _scales) {
          final at =
              'ar ${size.width.toInt()}×${size.height.toInt()} '
              '${brightness.name} ${scale}x';
          final tisch5 = await _evening(
            t,
            language: AppLanguage.ar,
            size: size,
            brightness: brightness,
            textScale: scale,
          );
          final found = <String, List<String>>{};
          await _tour(t, tisch5, (screen, root) async {
            found[screen] = _amountsIn(t, root);
          });
          expect(found.keys, _screens, reason: at);
          for (final screen in _screensWithAmounts) {
            expect(
              found[screen],
              isNotEmpty,
              reason: '$at, Bild "$screen": kein Betrag gefunden',
            );
          }
          // Die Gegenprobe: die Suche findet nicht alles, was nach Betrag
          // aussieht; ein Bild ohne Betrag bleibt leer.
          expect(found['Tisch wechseln'], isEmpty, reason: at);
        }
      }
    }
    handle.dispose();
  }, timeout: const Timeout(Duration(minutes: 3)));
}
