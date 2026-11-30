// Ohne Raum und ohne erfasste Allergene ist kein Tipp, kein Bildschirm, kein
// Ausdruck, kein gespeicherter Entwurf und kein Eintrag im Protokoll anders
// als in 1.14.0, im Imbiss und im Restaurant. Neu zu sehen sind dann nur die
// Karte "Räume" mit "Raum hinzufügen" in den Einstellungen (nur Restaurant)
// und die Zeile "Allergene" im Detail unter "Artikel". Der Test legt keine
// neuen Vorlagen an: Er vergleicht mit denselben Erwartungen wie
// `stufe_3a_off_test.dart` (Küchenbon, Bestellungen, Protokoll, Entwurf).
// [_newKeys] trägt schon alle neuen Schlüssel der Stufe 3b; spätere Aufgaben
// ändern die Liste nur, wenn sich ein Schlüssel des Plans ändert.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/devices/card_terminal.dart';
import 'package:kassa/devices/device_providers.dart';
import 'package:kassa/devices/escpos.dart';
import 'package:kassa/devices/kitchen_ticket_image.dart';
import 'package:kassa/devices/mono_image.dart';
import 'package:kassa/devices/printer.dart';
import 'package:kassa/domain/kitchen_ticket.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/receipt_layout.dart';
import 'package:kassa/features/kassa/sale_service.dart';
import 'package:kassa/features/orders/order_kitchen.dart';
import 'package:kassa/features/login/session.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/receipt_layout_test.dart' as bon;
import '../support/cash_pump.dart';
import '../support/demo_fixtures.dart';
import '../support/fake_devices.dart';
import '../support/items_pump.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';
import '../support/sales.dart';

/// Die Schlüssel, die die Stufe 3b dazubringt (Räume, Tischplan,
/// Allergene). Ein Schlüssel mit `-` am Ende steht für alle mit diesem
/// Anfang. Ohne Raum und ohne erfasste Allergene steht keiner im Baum, außer
/// denen in [_settingsOnly] und [_detailOnly].
const _newKeys = <String>[
  // Räume: Karte in den Einstellungen, Blatt der Namen, Block je Raum.
  'room-section',
  'room-add',
  'room-name-sheet',
  'room-name-',
  'room-block-',
  'room-first-',
  'room-count-',
  'room-range-',
  'room-remove-',
  'room-tables-hint',
  // Räume in der Übersicht und in "Tisch wechseln".
  'room-tabs',
  'room-tab-',
  'move-room-',
  // Tischplan: zeigen und anordnen.
  'floor-plan',
  'plan-table-',
  'plan-rest',
  'plan-rest-',
  'plan-arrange',
  'plan-arrange-view',
  'plan-arrange-done',
  'plan-cell-',
  'plan-shape-',
  'plan-take-out',
  'plan-no-space',
  // Allergene: Detail und Zeile unter "Artikel", Blatt, Druck der Liste,
  // Blatt "Ausverkauft".
  'detail-allergens',
  'detail-allergens-value',
  'row-allergens-',
  'allergen-sheet',
  'allergen-toggle-',
  'allergen-save',
  'allergen-reset',
  'allergen-back',
  'allergen-print',
  'allergen-print-failed',
  'sold-out-allergens',
  'sold-out-allergens-',
  'sold-out-allergens-letters',
  // Punkte aus Stufe 3a: Drucker der Station suchen.
  'station-printer-search-',
];

/// Die Schlüssel, die in den Einstellungen bei "Restaurant" auch ohne Raum
/// dastehen dürfen: die Karte "Räume" und "Raum hinzufügen". Nirgends sonst.
const _settingsOnly = {'room-section', 'room-add'};

/// Die Schlüssel, die im Detail unter "Artikel" auch ohne erfasste Allergene
/// dastehen dürfen: die Zeile "Allergene" und ihr Wert. Nirgends sonst.
const _detailOnly = {'detail-allergens', 'detail-allergens-value'};

/// Kein Schlüssel aus [_newKeys] steht im Baum, außer denen in [except].
void _expectNoNewKey(String where, {Set<String> except = const {}}) {
  for (final k in _newKeys) {
    if (except.contains(k)) continue;
    final finder = k.endsWith('-')
        ? find.byWidgetPredicate(
            (w) => switch (w.key) {
              ValueKey<String>(:final value) => value.startsWith(k),
              _ => false,
            },
          )
        : find.byKey(Key(k));
    expect(finder, findsNothing, reason: '$where: $k');
  }
}

/// Eine Kassa ohne Raum und ohne erfasste Allergene.
Future<void> _expectNothingSet(WidgetTester t) async {
  final s = await containerOf(t).read(settingsRepositoryProvider).current();
  expect(s.rooms, isEmpty);
  final c = await containerOf(t).read(catalogRepositoryProvider).current();
  expect(c!.items, isNotEmpty);
  expect([for (final i in c.items) i.allergens], everyElement(isNull));
}

/// Wählt die Kategorie des Artikels und hält die Taste gedrückt.
Future<void> _longPress(WidgetTester t, String id) async {
  await t.tap(find.byKey(Key('cat-${catalog.item(id).categoryId}')));
  await t.pump();
  await t.longPress(find.byKey(Key('item-$id')));
  await t.pumpAndSettle();
}

Future<void> _closeSheet(WidgetTester t) async {
  await t.tapAt(const Offset(4, 4));
  await t.pumpAndSettle();
}

/// Kassa mit gefülltem Bon, bar verkauft, "Verkauf fertig", Bons.
Future<void> _sellAndLook(WidgetTester t) async {
  await _expectNothingSet(t);
  await tapItem(t, 'cola');
  await tapItem(t, 'teigtaschen');
  await t.pumpAndSettle();
  _expectNoNewKey('Kassa');
  // Der gespeicherte Entwurf: Zeilen mit Kennung, Artikel, Menge und
  // Optionen, sonst nichts (kein Gang, keine Station).
  final draft = jsonDecode((await draftOf(t))!) as Map<String, dynamic>;
  expect(draft, {
    'lines': [
      {
        'lineId': isA<String>(),
        'itemId': 'cola',
        'quantity': 1,
        'optionIds': <String>[],
      },
      {
        'lineId': isA<String>(),
        'itemId': 'teigtaschen',
        'quantity': 1,
        'optionIds': <String>[],
      },
    ],
  });

  await t.tap(find.byKey(const Key('pay-cash')));
  await t.pumpAndSettle();
  _expectNoNewKey('Bar');
  await t.tap(find.byKey(const Key('finish-sale')));
  await t.pumpAndSettle();
  expect(find.byKey(const Key('next-customer')), findsOneWidget);
  _expectNoNewKey('Verkauf fertig');
  expect(
    await queryRows(t, 'SELECT position, kind, amount_cents FROM payments'),
    [
      {'position': 0, 'kind': 'cash', 'amount_cents': 965},
    ],
  );
  expect(await queryRows(t, 'SELECT id FROM orders'), isEmpty);
  expect(await draftOf(t), isNull);

  await t.tap(find.byKey(const Key('next-customer')));
  await t.pumpAndSettle();
  _expectNoNewKey('Kassa leer');

  await t.tap(find.byKey(const Key('tab-Bons')));
  await t.pumpAndSettle();
  _expectNoNewKey('Bons');
  await t.tap(find.byKey(const Key('receipt-1')));
  await t.pumpAndSettle();
  expect(find.byKey(const Key('detail-total')), findsOneWidget);
  _expectNoNewKey('Bon-Detail');

  if (containerOf(t).read(sessionProvider)!.isChef) {
    await t.tap(find.byKey(const Key('tab-Abschluss')));
    await t.pumpAndSettle();
    _expectNoNewKey('Abschluss');
  }
}

final MonoImage _tinyImage = MonoImage(8, 2, Uint8List.fromList([0x81, 0x18]));

/// Zählender Drucker-Ersatz.
class _Transport implements PrinterTransport {
  final sent = <Uint8List>[];

  @override
  void startCall(Duration limit) {}

  @override
  void abandon() {}

  @override
  Future<int?> status(List<int> request) async => null;

  @override
  Future<void> send(Uint8List bytes) async => sent.add(bytes);
}

/// Menge, Name und Optionen der Zeilen eines Zettels, als Text.
List<String> _linesOf(KitchenTicket t) => [
  for (final l in t.lines)
    '${l.quantity} ${l.name}'
        '${l.options.isEmpty ? '' : ' [${l.options.join(', ')}]'}',
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBundledFonts);

  testWidgets('Imbiss: Kassa, Bezahlen bar, Verkauf fertig, Bons, Bon-Detail, '
      'Abschluss: kein neuer Schlüssel, Entwurf wie in 1.14.0', (t) async {
    await pumpKassa(t);
    expect(containerOf(t).read(sessionProvider)?.isChef, isFalse);
    await _sellAndLook(t);
  });

  testWidgets('Imbiss, Chef angemeldet: auch für ihn kein neuer Schlüssel', (
    t,
  ) async {
    await pumpKassa(t, pin: '4711');
    expect(containerOf(t).read(sessionProvider)?.isChef, isTrue);
    await _sellAndLook(t);
  });

  testWidgets('Imbiss, Bezahlen mit Karte: kein neuer Schlüssel', (t) async {
    await pumpKassa(
      t,
      overrides: await memoryOverrides(
        terminal: FakeCardTerminal(
          statusValue: const CardTerminalStatus(
            CardTerminalState.ready,
            merchantName: 'MH12345',
          ),
        ),
      ),
    );
    await _expectNothingSet(t);
    await tapItem(t, 'cola');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('pay-card')));
    await t.pump();
    _expectNoNewKey('Karte');
    await t.pump(const Duration(seconds: 3));
    await t.pumpAndSettle();
    _expectNoNewKey('Karte bezahlt');
  });

  testWidgets('Restaurant: Übersicht, Bestellung mit zwei Runden, Zahlen: '
      'kein neuer Schlüssel', (t) async {
    await pumpRestaurant(t);
    await _expectNothingSet(t);
    _expectNoNewKey('Übersicht');
    await tisch5(ordersOf(t), staff: await staffOf(t));
    await t.pumpAndSettle();
    _expectNoNewKey('Übersicht mit Bestellung');
    await t.tap(find.byKey(const Key('table-tile-5')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('ordered-lines')), findsOneWidget);
    _expectNoNewKey('Bestellung');
    await t.tap(find.byKey(const Key('pay-order')));
    await t.pumpAndSettle();
    _expectNoNewKey('Zahlen');
    await t.tap(find.byKey(const Key('pay-all')));
    await t.pumpAndSettle();
    _expectNoNewKey('Zahl-Ansicht');
  });

  testWidgets('Restaurant über die Bildschirme: Bestellen, Storno, Tisch '
      'wechseln: kein neuer Schlüssel, Zettel und Protokoll wie in 1.14.0', (
    t,
  ) async {
    final kitchenPrinter = FakePrinter();
    final tickets = <KitchenTicket>[];
    await pumpRestaurant(
      t,
      extra: [
        kitchenPrinterProvider.overrideWithValue(kitchenPrinter),
        kitchenImageRendererProvider.overrideWithValue((
          ticket, {
          required widthDots,
        }) async {
          tickets.add(ticket);
          return MonoImage(8, 2, Uint8List.fromList([0x81, 0x18]));
        }),
      ],
    );
    await setSettings(
      t,
      (s) => s.copyWith(
        printerKind: PrinterKind.network,
        printerAddress: '192.168.0.50',
        kitchenMode: KitchenMode.kitchenPrinter,
        kitchenPrinterKind: PrinterKind.network,
        kitchenPrinterAddress: '192.168.0.60',
      ),
    );
    await _expectNothingSet(t);
    Future<void> tap(String key) async {
      await t.ensureVisible(find.byKey(Key(key)));
      await t.pumpAndSettle();
      await t.tap(find.byKey(Key(key)));
      await t.pumpAndSettle();
    }

    // Bestellen: Cola und Bowl.
    await t.tap(find.byKey(const Key('table-tile-5')));
    await t.pumpAndSettle();
    await tapItem(t, 'cola');
    await tapItem(t, 'huhn-bowl');
    await t.pumpAndSettle();
    await t.tap(find.byKey(Key('opt-${xxl.id}')));
    await t.pump();
    await t.tap(find.byKey(Key('opt-${nudeln.id}')));
    await t.pump();
    await tap('add-to-cart');
    _expectNoNewKey('Bestellung');
    await tap('place-order');
    _expectNoNewKey('Übersicht');
    expect(kitchenPrinter.rasters, hasLength(1));
    final order = (await ordersOf(t).forBons()).single;
    final cola = lineOfItem(order, 'cola');
    final bowl = lineOfItem(order, 'huhn-bowl');

    // Storno der Cola.
    await t.tap(find.byKey(const Key('table-tile-5')));
    await t.pumpAndSettle();
    await tap('ordered-line-${cola.id}');
    expect(find.byKey(const Key('cancel-sheet')), findsOneWidget);
    _expectNoNewKey('Storno-Blatt');
    await tap('cancel-reason-wrongEntry');
    await tap('cancel-confirm');
    _expectNoNewKey('Bestellung nach Storno');

    // Tisch wechseln.
    await tap('order-more');
    await tap('order-more-move');
    expect(find.byKey(const Key('move-table-sheet')), findsOneWidget);
    _expectNoNewKey('Tisch wechseln');
    await tap('move-table-8');
    _expectNoNewKey('Bestellung an Tisch 8');

    expect(kitchenPrinter.rasters, hasLength(3));
    expect(printerOf(t).rasters, isEmpty);
    expect([for (final k in tickets) k.title], ['KÜCHE', 'KÜCHE', 'KÜCHE']);
    expect(
      [for (final k in tickets) k.kind],
      [
        KitchenTicketKind.order,
        KitchenTicketKind.voided,
        KitchenTicketKind.moved,
      ],
    );
    expect(
      [for (final k in tickets) k.orderName],
      ['Tisch 5', 'Tisch 5', 'Tisch 8'],
    );
    expect([for (final k in tickets) k.banner], [null, 'STORNO', null]);
    expect(tickets[2].note, 'Tisch 5 ist jetzt Tisch 8');
    expect(_linesOf(tickets[0]), [
      '1 Cola 0,33 l',
      '1 Huhn Bowl [XXL, Nudeln]',
    ]);
    expect(_linesOf(tickets[1]), ['1 Cola 0,33 l']);
    for (final k in tickets) {
      expect(k.language, AppLanguage.de);
      expect(k.number, isNull);
      expect([for (final l in k.lines) l.heading], everyElement(isNull));
      expect([for (final l in k.lines) l.info], everyElement(isNull));
    }

    final events = await ordersOf(t).events(order.id);
    expect(
      [for (final e in events) e.kind],
      [
        OrderEventKind.opened,
        OrderEventKind.round,
        OrderEventKind.lineCancelled,
        OrderEventKind.moved,
      ],
    );
    expect(events[1].details, {
      'round': 1,
      'roundId': isA<String>(),
      'lines': [
        {
          'lineId': cola.id,
          'itemId': 'cola',
          'name': 'Cola 0,33 l',
          'quantity': 1,
          'unitPriceCents': 290,
          'unitDepositCents': 25,
          'taxPercent': 20,
          'options': <String>[],
          'forKitchen': true,
        },
        {
          'lineId': bowl.id,
          'itemId': 'huhn-bowl',
          'name': 'Huhn Bowl',
          'quantity': 1,
          'unitPriceCents': 1190,
          'unitDepositCents': 0,
          'taxPercent': 10,
          'options': ['XXL', 'Nudeln'],
          'forKitchen': true,
        },
      ],
    });
    expect(events[2].details, {
      'lineId': cola.id,
      'name': 'Cola 0,33 l',
      'quantity': 1,
      'reason': 'wrong_entry',
      'cents': 315,
    });
    expect(events[3].details, {
      'fromKind': 'table',
      'fromNumber': 5,
      'toKind': 'table',
      'toNumber': 8,
      'fromName': 'Tisch 5',
      'toName': 'Tisch 8',
    });
  });

  testWidgets('Imbiss, Einstellungen (Chef): kein neuer Schlüssel, auch '
      'keine Karte "Räume"', (t) async {
    await pumpKassa(t, pin: '4711');
    await _expectNothingSet(t);
    await t.tap(find.byKey(const Key('settings')));
    await t.pumpAndSettle();
    // Der Bildschirm ist da.
    expect(find.byKey(const Key('kitchen-card')), findsOneWidget);
    _expectNoNewKey('Einstellungen Imbiss');
    expect(find.byKey(const Key('room-section')), findsNothing);
    expect(find.byKey(const Key('room-add')), findsNothing);
  });

  testWidgets('Restaurant, Einstellungen (Chef): kein neuer Schlüssel außer '
      'der Karte "Räume" mit "Raum hinzufügen"', (t) async {
    await pumpKassa(t, pin: '4711');
    await setSettings(
      t,
      (s) => s.copyWith(
        registerKind: RegisterKind.restaurant,
        tableCount: 12,
        kitchenMode: KitchenMode.receiptPrinter,
      ),
    );
    await _expectNothingSet(t);
    await t.tap(find.byKey(const Key('settings')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('kitchen-card')), findsOneWidget);
    _expectNoNewKey('Einstellungen Restaurant', except: _settingsOnly);
    // Neu sichtbar sind genau die Karte "Räume" und "Raum hinzufügen".
    expect(find.byKey(const Key('room-section')), findsOneWidget);
    expect(find.byKey(const Key('room-add')), findsOneWidget);
    // Die Zahl der Tische steht wie in 1.14.0 in den Einstellungen.
    expect(
      (await containerOf(t).read(settingsRepositoryProvider).current())
          .tableCount,
      12,
    );
  });

  testWidgets('Imbiss: langer Tipp auf einen Artikel: das Blatt "Ausverkauft" '
      'wie in 1.14.0, kein neuer Schlüssel', (t) async {
    await pumpKassa(t);
    await _expectNothingSet(t);
    await _longPress(t, 'huhn-bowl');
    expect(find.byKey(const Key('sold-out-sheet')), findsOneWidget);
    expect(find.byKey(const Key('sold-out-mark')), findsOneWidget);
    _expectNoNewKey('Blatt Ausverkauft');
    await _closeSheet(t);
    expect(find.byKey(const Key('sold-out-sheet')), findsNothing);
    _expectNoNewKey('Kassa nach dem Blatt');
  });

  testWidgets('Restaurant: langer Tipp auf einen Artikel in der Bestellung: '
      'kein neuer Schlüssel', (t) async {
    await pumpRestaurant(t);
    await _expectNothingSet(t);
    await t.tap(find.byKey(const Key('table-tile-5')));
    await t.pumpAndSettle();
    await _longPress(t, 'cola');
    expect(find.byKey(const Key('sold-out-sheet')), findsOneWidget);
    _expectNoNewKey('Blatt Ausverkauft in der Bestellung');
    await _closeSheet(t);
    _expectNoNewKey('Bestellung nach dem Blatt');
  });

  testWidgets('"Artikel": Liste ohne neuen Schlüssel; im Detail nur die Zeile '
      '"Allergene"', (t) async {
    await pumpItems(t, category: 'getraenke');
    await _expectNothingSet(t);
    expect(find.byKey(const Key('row-cola')), findsOneWidget);
    _expectNoNewKey('Artikel, Liste', except: _detailOnly);
    await t.tap(find.byKey(const Key('row-cola')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('detail-price')), findsOneWidget);
    _expectNoNewKey('Artikel, Detail', except: _detailOnly);
    await selectCategory(t, 'bowls');
    _expectNoNewKey('Artikel, Bowls', except: _detailOnly);
  });

  testWidgets('"Artikel": das Detail eines Artikels aus 1.14.0 zeigt die Zeile '
      '"Allergene" mit "Nicht erfasst"', (t) async {
    await pumpItems(t, category: 'getraenke');
    await _expectNothingSet(t);
    await t.tap(find.byKey(const Key('row-cola')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('detail-allergens')), findsOneWidget);
    expect(
      t.widget<Text>(find.byKey(const Key('detail-allergens-value'))).data,
      'Nicht erfasst',
    );
    // In der Liste steht dazu nichts.
    expect(find.byKey(const Key('row-allergens-cola')), findsNothing);
  });

  testWidgets('Gegenprobe: mit einem erfassten Artikel erscheinen der Block im '
      'Blatt "Ausverkauft" und die Taste "Allergenliste drucken"', (t) async {
    await pumpItems(t, category: 'getraenke');
    await _expectNothingSet(t);
    expect(find.byKey(const Key('allergen-print')), findsNothing);
    await containerOf(t)
        .read(catalogRepositoryProvider)
        .setItemAllergens('cola', {'G'});
    await t.pumpAndSettle();
    expect(find.byKey(const Key('allergen-print')), findsOneWidget);
    await t.tap(find.byKey(const Key('tab-Kassa')));
    await t.pumpAndSettle();
    await _longPress(t, 'cola');
    expect(find.byKey(const Key('sold-out-allergens')), findsOneWidget);
    expect(find.byKey(const Key('sold-out-allergens-G')), findsOneWidget);
    await _closeSheet(t);
    await _longPress(t, 'huhn-bowl');
    expect(
      find.byKey(const Key('sold-out-allergens-unknown')),
      findsOneWidget,
    );
  });

  testWidgets('Restaurant, Chef: Bons (Reiter Bestellungen, Protokoll), '
      'Artikel und Abschluss: kein neuer Schlüssel', (t) async {
    await pumpKassa(t, pin: '4711');
    await setSettings(
      t,
      (s) => s.copyWith(registerKind: RegisterKind.restaurant, tableCount: 12),
    );
    await _expectNothingSet(t);
    final order = await tisch5(ordersOf(t), staff: await staffOf(t, '4711'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('tab-Bons')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('bons-tab-orders')));
    await t.pumpAndSettle();
    _expectNoNewKey('Bons, Bestellungen');
    await t.tap(find.byKey(Key('order-row-${order.id}')));
    await t.pumpAndSettle();
    _expectNoNewKey('Bons, Protokoll');
    await t.tap(find.byKey(const Key('tab-Artikel')));
    await t.pumpAndSettle();
    _expectNoNewKey('Artikel', except: _detailOnly);
    await t.tap(find.byKey(const Key('tab-Abschluss')));
    await t.pumpAndSettle();
    _expectNoNewKey('Abschluss');
  });

  testWidgets('Restaurant: der Entwurf der Bestellung ist gespeichert wie in '
      '1.14.0: Zeilen mit Kennung, Artikel, Menge und Optionen, kein Gang, '
      'keine Station', (t) async {
    await pumpRestaurant(t);
    await _expectNothingSet(t);
    await t.tap(find.byKey(const Key('table-tile-5')));
    await t.pumpAndSettle();
    await tapItem(t, 'cola');
    await tapItem(t, 'teigtaschen');
    await tapItem(t, 'cola');
    await t.pumpAndSettle();
    _expectNoNewKey('Bestellung mit Entwurf');
    final rows = await queryRows(t, 'SELECT id, draft_json FROM orders');
    expect(rows, hasLength(1));
    expect(jsonDecode(rows.single['draft_json']! as String), {
      'lines': [
        {
          'lineId': isA<String>(),
          'itemId': 'cola',
          'quantity': 2,
          'optionIds': <String>[],
        },
        {
          'lineId': isA<String>(),
          'itemId': 'teigtaschen',
          'quantity': 1,
          'optionIds': <String>[],
        },
      ],
    });
    // Ohne Zeilen in "Neu" und ohne bestellte Zeile fällt die Bestellung weg.
    await t.tap(find.byKey(const Key('back-to-tables')));
    await t.pumpAndSettle();
    _expectNoNewKey('Übersicht mit Entwurf');
    // Nach einem Neustart steht derselbe Entwurf da.
    await pumpKassa(t, sameDatabase: true);
    expect(
      (await queryRows(t, 'SELECT draft_json FROM orders')).single['draft_json'],
      rows.single['draft_json'],
    );
  });

  group('gedruckt und gespeichert', () {
    late TestShop shop;
    late ProviderContainer container;
    late List<KitchenTicket> rendered;
    late _Transport receiptT;
    late _Transport kitchenT;

    final raster = encodeRasterTicket(_tinyImage);

    setUp(() async {
      shop = await TestShop.open();
      rendered = [];
      receiptT = _Transport();
      kitchenT = _Transport();
      container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(shop.db),
          clockProvider.overrideWithValue(shop.clock),
          transportFactoryProvider.overrideWithValue(
            (settings) =>
                settings.printerAddress == '192.168.0.50' ? receiptT : kitchenT,
          ),
          kitchenImageRendererProvider.overrideWithValue((
            ticket, {
            required widthDots,
          }) async {
            rendered.add(ticket);
            return _tinyImage;
          }),
        ],
      );
      container.listen(receiptPrinterProvider, (_, _) {});
      container.listen(kitchenPrinterProvider, (_, _) {});
      final repo = container.read(settingsRepositoryProvider);
      await repo.save(
        (await repo.current()).copyWith(
          printerKind: PrinterKind.network,
          printerAddress: '192.168.0.50',
          cashDrawerEnabled: false,
          kitchenMode: KitchenMode.receiptPrinter,
        ),
      );
      for (var i = 0; i < 100; i++) {
        final s = container.read(settingsStreamProvider).value;
        final c = container.read(catalogStreamProvider).value;
        if (s?.kitchenMode == KitchenMode.receiptPrinter && c != null) return;
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      fail('Einstellungen kamen nicht an');
    });
    tearDown(() async {
      container.dispose();
      await shop.close();
    });

    test('Imbiss: der gedruckte Bon und der Küchenbon sind die aus 1.14.0: '
        'Bon, dann Küchenbon KÜCHE mit allen Zeilen, am Bondrucker', () async {
      final r = await container
          .read(saleServiceProvider)
          .completeCash(
            saleId: 's1',
            cart: cart,
            givenCents: 2000,
            staff: shop.anna,
          );
      expect((await r.print).ok, isTrue);
      expect((await r.kitchen)!.ok, isTrue);
      expect(receiptT.sent, [
        encodeEscPos(layoutReceipt(r.receipt, catalog.business)),
        raster,
      ]);
      expect(kitchenT.sent, isEmpty);
      // Der Bon: die festen Zeilen des Barbons aus `receipt_layout_test.dart`
      // (1.14.0), nicht das, was der Code von heute daraus macht.
      expect(
        bon.texts(layoutReceipt(r.receipt, bon.business)),
        containsAllInOrder([
          'Musterstraße 1',
          '1010 Wien',
          'UID ATU12345678',
          '-' * 48,
          bon.row('Bon Nr. 1', '17.11.2026 11:00'),
          'Bedienung: Anna',
          bon.row('2 x Cola 0,33 l', '5,80'),
          '    je 2,90',
          bon.row('1 x Huhn Bowl', '11,90'),
          '    XXL (+2,00)',
          '    Nudeln',
          bon.row('Pfand', '0,50'),
          bon.row('SUMME EUR', '18,20'),
          bon.row('20 % MwSt 0,97  Netto 4,83', '5,80'),
          bon.row('10 % MwSt 1,08  Netto 10,82', '11,90'),
          bon.row('Bar', '18,20'),
          bon.row('Gegeben', '20,00'),
          bon.row('Rückgeld', '1,80'),
          'Danke und bis bald!',
          'TESTBON',
          'Keine gültige Rechnung',
        ]),
      );
      // Der Zettel: jedes Feld, auch die neuen, ist wie in 1.14.0.
      final t = rendered.single;
      expect(t.language, AppLanguage.de);
      expect(t.kind, KitchenTicketKind.order);
      expect(t.title, 'KÜCHE');
      expect(t.banner, isNull);
      expect(t.number, r.receipt.number);
      expect(t.time, r.receipt.createdAt);
      expect(t.staffName, 'Anna');
      expect(t.orderName, isNull);
      expect(t.note, isNull);
      expect(t.lines, hasLength(2));
      expect(t.lines[0].quantity, 2);
      expect(t.lines[0].name, 'Cola 0,33 l');
      expect(t.lines[1].quantity, 1);
      expect(t.lines[1].name, 'Huhn Bowl');
      expect(t.lines[1].options, ['XXL', 'Nudeln']);
      for (final l in t.lines) {
        expect(l.info, isNull);
        expect(l.heading, isNull);
      }
      // Und das Bild ist das des Zettels, wie 1.14.0 ihn aus diesen Feldern
      // zeichnet (nur die Felder, die es damals gab).
      final expected = await renderKitchenTicket(
        KitchenTicket(
          language: AppLanguage.de,
          kind: KitchenTicketKind.order,
          title: 'KÜCHE',
          number: r.receipt.number,
          time: r.receipt.createdAt,
          staffName: 'Anna',
          lines: const [
            KitchenLine(quantity: 2, name: 'Cola 0,33 l'),
            KitchenLine(
              quantity: 1,
              name: 'Huhn Bowl',
              options: ['XXL', 'Nudeln'],
            ),
          ],
        ),
        widthDots: 576,
      );
      final actual = await renderKitchenTicket(t, widthDots: 576);
      expect((actual.width, actual.height), (expected.width, expected.height));
      expect(actual.bits, expected.bits);
    });

    test('Restaurant: Bestellung mit zwei Runden, Storno, Tischwechsel, '
        'Zahlen: Protokoll und Zettel wie in 1.14.0', () async {
      final orders = container.read(orderRepositoryProvider);
      final slips = container.read(kitchenSlipRepositoryProvider);
      final kitchen = container.read(orderKitchenProvider);
      await tisch5(orders);
      var order = (await orders.find(tisch5Id))!;
      final cola = lineOfItem(order, 'cola');
      final bowl = lineOfItem(order, 'huhn-bowl');
      final teig = lineOfItem(order, 'teigtaschen');

      var events = await orders.events(tisch5Id);
      expect(events[0].details, {
        'kind': 'table',
        'number': 5,
        'name': 'Tisch 5',
      });
      expect(events[1].details, {
        'round': 1,
        'roundId': 'tisch-5-runde-1',
        'lines': [
          {
            'lineId': cola.id,
            'itemId': 'cola',
            'name': 'Cola 0,33 l',
            'quantity': 2,
            'unitPriceCents': 290,
            'unitDepositCents': 25,
            'taxPercent': 20,
            'options': <String>[],
            'forKitchen': true,
          },
          {
            'lineId': bowl.id,
            'itemId': 'huhn-bowl',
            'name': 'Huhn Bowl',
            'quantity': 1,
            'unitPriceCents': 1190,
            'unitDepositCents': 0,
            'taxPercent': 10,
            'options': ['XXL', 'Nudeln'],
            'forKitchen': true,
          },
        ],
      });
      expect(events[2].details['round'], 2);
      expect(events[2].details.keys.toSet(), {'round', 'roundId', 'lines'});
      expect(events[2].details['lines'], [
        {
          'lineId': teig.id,
          'itemId': 'teigtaschen',
          'name': 'Teigtaschen',
          'quantity': 1,
          'unitPriceCents': 650,
          'unitDepositCents': 0,
          'taxPercent': 10,
          'options': <String>[],
          'forKitchen': true,
        },
      ]);
      // Je Runde ein Zettel der Küche.
      expect(
        [for (final s in await slips.forOrder(tisch5Id)) (s.kind, s.station)],
        [
          (KitchenSlipKind.round, 'kitchen'),
          (KitchenSlipKind.round, 'kitchen'),
        ],
      );
      for (final s in await slips.forOrder(tisch5Id)) {
        expect((await kitchen.printSlip(s.id))!.ok, isTrue);
      }
      expect(rendered, hasLength(2));
      expect([for (final t in rendered) t.title], ['KÜCHE', 'KÜCHE']);
      expect([for (final t in rendered) t.orderName], ['Tisch 5', 'Tisch 5']);
      expect([for (final t in rendered) t.number], [null, null]);
      expect(_linesOf(rendered[0]), [
        '2 Cola 0,33 l',
        '1 Huhn Bowl [XXL, Nudeln]',
      ]);
      expect(_linesOf(rendered[1]), ['1 Teigtaschen']);

      // Storno einer Cola.
      rendered.clear();
      final cancelled = await orders.cancel(
        tisch5Id,
        lineId: cola.id,
        quantity: 1,
        reason: CancelReason.wrongEntry,
        staff: orderStaff,
        kitchenOn: true,
      );
      events = await orders.events(tisch5Id);
      expect(events.last.details, {
        'lineId': cola.id,
        'name': 'Cola 0,33 l',
        'quantity': 1,
        'reason': 'wrong_entry',
        'cents': 315,
      });
      expect((await kitchen.printSlip(cancelled.slip!.id))!.ok, isTrue);
      expect(rendered.single.kind, KitchenTicketKind.voided);
      expect(rendered.single.banner, 'STORNO');
      expect(rendered.single.title, 'KÜCHE');
      expect(_linesOf(rendered.single), ['1 Cola 0,33 l']);

      // Tischwechsel.
      rendered.clear();
      final moved = await orders.moveToTable(
        tisch5Id,
        8,
        staff: orderStaff,
        kitchenOn: true,
      );
      events = await orders.events(tisch5Id);
      expect(events.last.details, {
        'fromKind': 'table',
        'fromNumber': 5,
        'toKind': 'table',
        'toNumber': 8,
        'fromName': 'Tisch 5',
        'toName': 'Tisch 8',
      });
      expect((await kitchen.printSlip(moved.slip!.id))!.ok, isTrue);
      expect(rendered.single.kind, KitchenTicketKind.moved);
      expect(rendered.single.note, 'Tisch 5 ist jetzt Tisch 8');
      expect(rendered.single.orderName, 'Tisch 8');
      expect(rendered.single.title, 'KÜCHE');

      // Alles Offene bar zahlen.
      order = (await orders.find(tisch5Id))!;
      final receipt = await shop.receipts.finalizeCashSale(
        saleId: 'b1',
        cart: billOf(order),
        givenCents: 2155,
        staff: shop.anna,
      );
      events = await orders.events(tisch5Id);
      expect(
        [for (final e in events) e.kind],
        [
          OrderEventKind.opened,
          OrderEventKind.round,
          OrderEventKind.round,
          OrderEventKind.lineCancelled,
          OrderEventKind.moved,
          OrderEventKind.paid,
          OrderEventKind.closed,
        ],
      );
      expect(events[5].details, {
        'receiptId': 'b1',
        'receiptNumber': receipt.number,
        'totalCents': 2155,
        'units': [
          for (final l in order.openLines)
            {'lineId': l.id, 'quantity': l.openQuantity},
        ],
      });
      expect(events[6].details, isEmpty);
      // Gedruckt wurde nichts außer den vier Zetteln, alle am Bondrucker.
      expect(receiptT.sent, [raster, raster, raster, raster]);
      expect(kitchenT.sent, isEmpty);
      for (final s in await slips.forOrder(tisch5Id)) {
        expect(s.station, 'kitchen');
        expect(s.state, KitchenSlipState.printed);
      }
    });
  });
}
