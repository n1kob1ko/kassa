// Stufe 3b, Task 14 (Spec 3 "Fünf Sprachen", Spec 7): jeder neue Bildschirm
// der Räume, des Tischplans und der Allergene in allen Sprachen, hell und
// dunkel, mit Textgröße 1,0 und 1,3, auf 1280 × 800 und 1024 × 600. Geprüft
// wird jedes Bild wie in `l10n_stufe_3a_test.dart` (`support/l10n_check.dart`):
// nichts läuft über, kein Text ist abgeschnitten, keine Tippfläche unter 48 dp,
// Arabisch liest von rechts nach links (der Plan nicht), Beträge und Buchstaben
// von links nach rechts, und kein deutscher Text der Kassa bleibt in einer
// anderen Sprache stehen. Es entstehen keine Bilder.

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/allergen.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/room.dart';
import 'package:kassa/features/orders/tables_screen.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:kassa/ui/language_picker.dart' show LanguagePicker;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../support/demo_fixtures.dart';
import '../support/fake_devices.dart';
import '../support/items_pump.dart';
import '../support/kassa_pump.dart';
import '../support/l10n_check.dart';
import '../support/orders.dart';
import '../support/pump.dart' show memoryOverrides, pumpApp;
import '../support/rooms.dart';
import '../support/settings_pump.dart';

/// Die Größen, Helligkeiten und Schriftgrößen, die jede Sprache durchläuft.
const _looks = [
  (Size(1280, 800), Brightness.light, 1.0),
  (Size(1280, 800), Brightness.dark, 1.0),
  (Size(1024, 600), Brightness.light, 1.3),
  (Size(1024, 600), Brightness.dark, 1.3),
];

Finder _k(String key) => find.byKey(Key(key));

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

/// Schließt ein Blatt mit einem Tipp daneben.
Future<void> _closeSheet(WidgetTester t) async {
  await t.tapAt(const Offset(4, 4));
  await t.pumpAndSettle();
}

/// Die Namen der Räume, die laut Wörterbuch in der Sprache so heißen wie auf
/// Deutsch (Bar in Englisch, Türkisch, Serbisch und Kroatisch; Lokal in
/// Serbisch und Kroatisch).
const _sameName = {
  AppLanguage.en: {'Bar'},
  AppLanguage.tr: {'Bar'},
  AppLanguage.sr: {'Bar', 'Lokal'},
  AppLanguage.hr: {'Bar', 'Lokal'},
};

Set<String> _same(AppLanguage language) => _sameName[language] ?? const {};

/// Die sechs längsten Namen der Räume in [language]; chinesische Zeichen
/// zählen doppelt, sie sind doppelt so breit.
List<String> _longestRooms(AppLanguage language) {
  final texts = arbTexts(language.name);
  int width(String s) =>
      s.runes.fold(0, (a, r) => a + (r > 0x2E80 ? 2 : 1));
  final keys = [...roomKeys];
  keys.sort((a, b) {
    String name(String k) =>
        texts['roomName${k[0].toUpperCase()}${k.substring(1)}']!;
    return width(name(b)).compareTo(width(name(a)));
  });
  return keys.take(6).toList();
}

/// Eine Bestellung an Tisch [number] mit einem Artikel zu [cents], die
/// Zettel gedruckt.
Future<Order> _orderOf(WidgetTester t, int number, int cents) async {
  final placed = await ordersOf(t).placeRound(
    orderId: 'bestellung-tisch-$number',
    kind: OrderKind.table,
    number: number,
    roundId: 'tisch-$number-runde-1',
    lines: Cart.empty().add(
      cola.copyWith(priceCents: cents, depositCents: 0),
    ),
    staff: orderStaff,
    kitchenOn: true,
    kitchenSkipCategories: const {},
  );
  await _slips(t, placed.order.id, KitchenSlipState.printed);
  await t.pumpAndSettle();
  return placed.order;
}

Future<void> _slips(
  WidgetTester t,
  String orderId,
  KitchenSlipState state,
) async {
  final slips = containerOf(t).read(kitchenSlipRepositoryProvider);
  for (final s in await slips.forOrder(orderId)) {
    await slips.setState(s.id, state);
  }
}

// ---------------------------------------------------------------------------
// Die Bildschirme, jeder mit seinem eigenen Aufbau.

const _screensSettings = [
  'Karte Räume leer',
  'Karte Räume mit zwei Räumen',
  'Karte Räume Rückfrage',
  'Karte Räume Entfernen gesperrt',
  'Blatt der Namen',
];

/// Einstellungen: die Karte "Räume" und das Blatt der Namen.
Future<void> _tourSettings(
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
  await _show(t, 'room-section');
  await look('Karte Räume leer', _k('room-section'));
  await setRooms(t, beispielRooms());
  await _show(t, 'room-block-gastgarten');
  await look('Karte Räume mit zwei Räumen', _k('room-section'));
  await _tap(t, 'room-remove-gastgarten');
  await _show(t, 'room-remove-question');
  await look('Karte Räume Rückfrage', _k('room-section'));
  // Zwischen Rückfrage und Entfernen wird ein Tisch des Raums besetzt.
  await t.runAsync(() => tableOrder(ordersOf(t), number: 21));
  await t.pumpAndSettle();
  await _tap(t, 'room-remove-confirm');
  await _show(t, 'room-remove-blocked');
  await look('Karte Räume Entfernen gesperrt', _k('room-section'));
  await _tap(t, 'room-remove-back');
  await _tap(t, 'room-add');
  await look('Blatt der Namen', _k('room-name-sheet'));
  await _closeSheet(t);
  expect(_k('room-name-sheet'), findsNothing);
}

const _screensOverview = ['Übersicht mit sechs Räumen'];

/// Die Übersicht mit sechs Räumen mit den längsten Namen der Sprache, in
/// jedem Raum ein besetzter Tisch.
Future<void> _tourOverview(
  WidgetTester t,
  AppLanguage language,
  Size size,
  Brightness brightness,
  double scale,
  Look look,
) async {
  final rooms = [
    for (final (i, key) in _longestRooms(language).indexed)
      Room(key: key, first: 1 + i * 5, count: 5),
  ];
  await pumpChefRooms(
    t,
    rooms: rooms,
    size: size,
    brightness: brightness,
    textScale: scale,
    language: language,
  );
  for (var i = 0; i < 6; i++) {
    await tableOrder(ordersOf(t), number: 2 + i * 5);
  }
  await t.pumpAndSettle();
  await _show(t, 'room-tabs');
  await look('Übersicht mit sechs Räumen', find.byType(TablesScreen));
  // Jeder Raum ist erreichbar und zeigt seine fünf Tische.
  await _tap(t, 'room-tab-${rooms.last.key}');
  await look('Übersicht mit sechs Räumen', find.byType(TablesScreen));
}

const _screensPlan = [
  'Plan frei',
  'Plan besetzt mit allen Zeichen',
  'Anordnen mit gewähltem Tisch',
  'Anordnen mit Tisch ohne Platz',
  'Tisch wechseln mit Räumen',
];

/// Plan, Anordnen und "Tisch wechseln".
Future<void> _tourPlan(
  WidgetTester t,
  AppLanguage language,
  Size size,
  Brightness brightness,
  double scale,
  Look look,
) async {
  await pumpChefRooms(
    t,
    size: size,
    brightness: brightness,
    textScale: scale,
    language: language,
  );
  await _show(t, 'floor-plan');
  await look('Plan frei', find.byType(TablesScreen));

  // Tisch 1: Kartenzahlung offen (Schloss). Tisch 2: nur Entwurf (Punkt).
  // Tisch 3: Küchenbon fehlt und Gang wartet. Tisch 4: besetzt. Tisch 6:
  // besetzt mit großem Betrag in der Reihe darunter.
  final one = await _orderOf(t, 1, 2155);
  await ordersOf(t).lockForPayment(cart: billOf(one), paymentId: 'z-1');
  await draftOrder(t, orderId: 'tisch-2', kind: OrderKind.table, number: 2);
  final three = await ordersOf(t).placeRound(
    orderId: 'bestellung-tisch-3',
    kind: OrderKind.table,
    number: 3,
    roundId: 'tisch-3-runde-1',
    lines: const Cart.empty().add(cola).nextCourse(1).add(teigtaschen),
    staff: orderStaff,
    kitchenOn: true,
    kitchenSkipCategories: const {},
  );
  await _slips(t, three.order.id, KitchenSlipState.failed);
  await _orderOf(t, 4, 940);
  await _orderOf(t, 6, 123450);
  await t.pumpAndSettle();
  await _show(t, 'floor-plan');
  for (final (table, mark) in [
    (1, 'locked'),
    (2, 'draft'),
    (3, 'kitchen'),
    (3, 'waiting'),
  ]) {
    expect(
      find.descendant(
        of: _k('plan-table-$table'),
        matching: _k('plan-mark-$mark'),
      ),
      findsOneWidget,
      reason: 'Tisch $table Zeichen $mark',
    );
  }
  await look('Plan besetzt mit allen Zeichen', find.byType(TablesScreen));

  // Anordnen: ein Tisch im Plan gewählt, dann einer aus der Reihe.
  await _tap(t, 'plan-arrange');
  await _tap(t, 'plan-table-4');
  await look('Anordnen mit gewähltem Tisch', _k('plan-arrange-view'));
  await _tap(t, 'plan-rest-8');
  await look('Anordnen mit Tisch ohne Platz', _k('plan-arrange-view'));
  await _tap(t, 'plan-arrange-done');
  expect(_k('plan-arrange-view'), findsNothing);

  // Tisch wechseln: Tisch 6 an einen anderen Platz, mit Räumen.
  await _tap(t, 'plan-rest-6');
  await _tap(t, 'order-more');
  await _tap(t, 'order-more-move');
  await look('Tisch wechseln mit Räumen', _k('move-table-sheet'));
  await _closeSheet(t);
}

const _screensItems = [
  'Detail mit der Zeile Allergene nicht erfasst',
  'Blatt der Allergene',
  'Detail mit der Zeile Allergene erfasst',
  'Blatt der Allergene mit allen 14',
];

/// "Artikel": Detail mit der Zeile "Allergene" und das Blatt.
Future<void> _tourItems(
  WidgetTester t,
  AppLanguage language,
  Size size,
  Brightness brightness,
  double scale,
  Look look,
) async {
  await pumpItems(t, size: size, brightness: brightness, textScale: scale);
  await setSettings(t, (s) => s.copyWith(language: language));
  await openItem(t, 'cola');
  await _show(t, 'detail-allergens');
  await look(
    'Detail mit der Zeile Allergene nicht erfasst',
    _k('detail-allergens'),
  );
  await _tap(t, 'detail-allergens');
  await look('Blatt der Allergene', _k('allergen-sheet'));
  for (final letter in ['A', 'F', 'N']) {
    await _tap(t, 'allergen-toggle-$letter');
  }
  await _tap(t, 'allergen-save');
  await _show(t, 'detail-allergens');
  await look('Detail mit der Zeile Allergene erfasst', _k('detail-allergens'));
  await _tap(t, 'detail-allergens');
  for (final letter in allergenLetters) {
    if (!'AFN'.contains(letter)) await _tap(t, 'allergen-toggle-$letter');
  }
  await look('Blatt der Allergene mit allen 14', _k('allergen-sheet'));
}

const _screensKassa = ['Blatt beim langen Tipp mit allen 14 Allergenen'];

/// Das Blatt nach einem langen Tipp auf eine Artikeltaste, alle 14 erfasst.
Future<void> _tourKassa(
  WidgetTester t,
  AppLanguage language,
  Size size,
  Brightness brightness,
  double scale,
  Look look,
) async {
  await pumpKassa(
    t,
    overrides: [
      ...await memoryOverrides(),
      kitchenServiceProvider.overrideWithValue(FakeKitchenService()),
    ],
    size: size,
    brightness: brightness,
    textScale: scale,
  );
  await containerOf(
    t,
  ).read(catalogRepositoryProvider).setItemAllergens('huhn-bowl', {
    ...allergenLetters,
  });
  await setSettings(t, (s) => s.copyWith(language: language));
  await t.tap(_k('cat-${catalog.item('huhn-bowl').categoryId}'));
  await t.pumpAndSettle();
  await t.longPress(_k('item-huhn-bowl'));
  await t.pumpAndSettle();
  await look(
    'Blatt beim langen Tipp mit allen 14 Allergenen',
    _k('sold-out-sheet'),
  );
}


/// Die Zeilen eines Textes ([RichText]) im Bild.
int _lines(WidgetTester t, Finder text) {
  final box = t.renderObject<RenderParagraph>(text);
  final one = TextPainter(
    text: box.text,
    textDirection: box.textDirection,
    textScaler: box.textScaler,
    locale: box.locale,
  )..layout();
  final lines = (box.size.height / one.height).round();
  one.dispose();
  return lines;
}

/// Ob [text] nur Buchstaben von Allergenen sind ("A, F, N"): sie dürfen
/// weichen, wenn der Platz fehlt.
bool _isLetters(String text) => RegExp(r'^[A-R](, [A-R])*$').hasMatch(text);

/// Breite des Pfand-Textes der Zeile [id] und ob er gekürzt ist.
(double, bool) _deposit(WidgetTester t, String id) {
  final text = find
      .descendant(of: _k('row-$id'), matching: find.byType(RichText))
      .evaluate()
      .map((e) => e.renderObject)
      .whereType<RenderParagraph>()
      .singleWhere((b) => b.text.toPlainText().contains('0,25'));
  return (text.size.width, text.didExceedMaxLines);
}

/// Alle Texte in [root], die mit einer Auslassung enden müssten.
List<String> _shortened(WidgetTester t, Finder root) => [
  for (final e in find
      .descendant(of: root, matching: find.byType(RichText))
      .evaluate())
    if (e.renderObject case final RenderParagraph box
        when box.hasSize &&
            box.didExceedMaxLines &&
            !_isLetters(box.text.toPlainText()))
      box.text.toPlainText(),
];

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
    ('Räume in den Einstellungen', _tourSettings, _screensSettings),
    ('Übersicht mit sechs Räumen', _tourOverview, _screensOverview),
    ('Plan, Anordnen, Tisch wechseln', _tourPlan, _screensPlan),
    ('Allergene unter Artikel', _tourItems, _screensItems),
    ('Allergene beim langen Tipp', _tourKassa, _screensKassa),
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
                sameAsGerman: _same(language),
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

  // Kopf und Zeile unter "Artikel" mit erfassten Allergenen: die Taste
  // "Allergenliste drucken" steht in einer Zeile, kein Text mit Inhalt ist
  // zu "…" gekürzt (der Name der Kategorie, der Pfand in der Zeile).
  for (final language in AppLanguage.values) {
    for (final (size, brightness, scale) in _looks) {
      final at =
          '${language.name} ${size.width.toInt()}×${size.height.toInt()} '
          '${brightness.name} ${scale}x';
      testWidgets('$at: Artikel mit Allergenen: Kopf und Zeile ohne gekürzten '
          'Text', (t) async {
        final handle = t.ensureSemantics();
        try {
          await pumpItems(
            t,
            category: 'getraenke',
            size: size,
            brightness: brightness,
            textScale: scale,
          );
          await setSettings(t, (s) => s.copyWith(language: language));
          final repo = containerOf(t).read(catalogRepositoryProvider);
          await repo.setItemAllergens('cola', {'A', 'F', 'G', 'N', 'O'});
          await repo.setItemAllergens('limonade', {'G'});
          await t.pumpAndSettle();
          expect(_k('allergen-print'), findsOneWidget);
          expect(_k('row-allergens-cola'), findsOneWidget);
          await checkScreen(
            t,
            language,
            at,
            'Artikel Kopf',
            _k('items-head'),
            sameAsGerman: _same(language),
          );
          expect(
            _lines(
              t,
              find.descendant(
                of: _k('allergen-print'),
                matching: find.byType(Text),
              ),
            ),
            1,
            reason: '$at: "Allergenliste drucken" bricht um',
          );
          expect(
            _shortened(t, _k('items-head')),
            isEmpty,
            reason: '$at: Text im Kopf gekürzt',
          );
          final deposits = <String, (double, bool)>{};
          for (final id in ['cola', 'limonade']) {
            await checkScreen(
              t,
              language,
              at,
              'Artikel Zeile $id',
              _k('row-$id'),
              sameAsGerman: _same(language),
            );
            deposits[id] = _deposit(t, id);
          }
          // Die Buchstaben nehmen dem Pfand nichts weg: ohne sie ist der
          // Pfand genauso breit und genauso (un)gekürzt wie mit ihnen. Wo die
          // Zeile breit genug ist, steht er ganz.
          await repo.setItemAllergens('cola', null);
          await repo.setItemAllergens('limonade', null);
          await repo.setItemAllergens('eistee', {'G'});
          await t.pumpAndSettle();
          // Ausverkauft statt Pfand: dieselbe Regel.
          await t.runAsync(
            () async => containerOf(t)
                .read(soldOutRepositoryProvider)
                .mark('eistee', staff: await staffOf(t, '4711')),
          );
          await t.pumpAndSettle();
          Size soldOut() => t.getSize(_k('sold-out-row-eistee'));
          final plain = soldOut();
          await repo.setItemAllergens('eistee', {'A', 'F', 'G', 'N', 'O'});
          await t.pumpAndSettle();
          expect(
            soldOut().width,
            moreOrLessEquals(plain.width, epsilon: 0.5),
            reason: '$at: "Ausverkauft" mit Buchstaben schmaler',
          );
          await checkScreen(
            t,
            language,
            at,
            'Artikel Zeile ausverkauft',
            _k('row-eistee'),
            sameAsGerman: _same(language),
          );
          for (final id in ['cola', 'limonade']) {
            final (width, cut) = _deposit(t, id);
            final (withWidth, withCut) = deposits[id]!;
            expect(
              withWidth,
              moreOrLessEquals(width, epsilon: 0.5),
              reason: '$at: Pfand in der Zeile $id mit Buchstaben schmaler',
            );
            expect(withCut, cut, reason: '$at: Pfand in $id anders gekürzt');
            if (size.width > 1100) {
              expect(withCut, isFalse, reason: '$at: Pfand in $id gekürzt');
            }
          }
        } finally {
          handle.dispose();
        }
      });
    }
  }

  // Die Sprachtasten mit gewählter Sprache (Anmeldung und Einstellungen):
  // der Haken steht, wo er neben dem Namen keinen Platz hat, als kleines
  // Zeichen in der Ecke und überdeckt den Namen nicht.
  for (final language in AppLanguage.values) {
    for (final (size, brightness, scale) in _looks) {
      final at =
          '${language.name} ${size.width.toInt()}×${size.height.toInt()} '
          '${brightness.name} ${scale}x';

      void expectApart(WidgetTester t, String where) {
        final button = _k('language-${language.name}');
        final tick = find.descendant(
          of: button,
          matching: find.byIcon(LucideIcons.check),
        );
        final name = find.descendant(of: button, matching: find.byType(Text));
        expect(tick, findsOneWidget, reason: '$where: Haken fehlt');
        expect(name, findsOneWidget, reason: where);
        final tickRect = t.getRect(tick);
        final nameRect = t.getRect(name);
        expect(
          tickRect.overlaps(nameRect.deflate(0.5)),
          isFalse,
          reason: '$where: Haken $tickRect überdeckt den Namen $nameRect',
        );
        final buttonRect = t.getRect(button);
        expect(
          buttonRect.inflate(0.5).contains(tickRect.topLeft) &&
              buttonRect.inflate(0.5).contains(tickRect.bottomRight),
          isTrue,
          reason: '$where: Haken liegt nicht auf der Taste',
        );
        expect(
          buttonRect.inflate(0.5).contains(nameRect.topLeft) &&
              buttonRect.inflate(0.5).contains(nameRect.bottomRight),
          isTrue,
          reason: '$where: Name liegt nicht auf der Taste',
        );
      }

      testWidgets('$at: Sprachtasten in den Einstellungen: Haken und Name '
          'überdecken sich nicht', (t) async {
        final handle = t.ensureSemantics();
        try {
          await pumpSettings(
            t,
            size: size,
            brightness: brightness,
            textScale: scale,
          );
          await setSettings(t, (s) => s.copyWith(language: language));
          await _show(t, 'language-${language.name}');
          final picker = find.ancestor(
            of: _k('language-${language.name}'),
            matching: find.byType(LanguagePicker),
          );
          expect(picker, findsOneWidget);
          await checkScreen(
            t,
            language,
            at,
            'Sprachtasten Einstellungen',
            picker,
            sameAsGerman: {language.nativeName},
          );
          expectApart(t, '$at Einstellungen');
        } finally {
          handle.dispose();
        }
      });

      testWidgets('$at: Sprachtasten bei der Anmeldung: Haken und Name '
          'überdecken sich nicht', (t) async {
        final handle = t.ensureSemantics();
        try {
          await pumpApp(
            t,
            const KassaApp(),
            overrides: await memoryOverrides(),
            size: size,
            brightness: brightness,
            textScale: scale,
          );
          await t.pumpAndSettle();
          await setSettings(t, (s) => s.copyWith(language: language));
          await _tap(t, 'login-language');
          final picker = find.byType(LanguagePicker);
          expect(picker, findsOneWidget);
          await checkScreen(
            t,
            language,
            at,
            'Sprachtasten Anmeldung',
            picker,
            sameAsGerman: {language.nativeName},
          );
          expectApart(t, '$at Anmeldung');
        } finally {
          handle.dispose();
        }
      });
    }
  }

  // Arabisch: die Reihe der Räume und alle Blätter laufen von rechts, das
  // Raster des Plans nicht. Buchstaben stehen von links nach rechts.
  testWidgets('Arabisch: Räume und Blätter von rechts nach links, der Plan '
      'von links nach rechts', (t) async {
    final handle = t.ensureSemantics();
    try {
      TextDirection dir(Finder f) => Directionality.of(t.element(f.first));
      await pumpChefRooms(t, language: AppLanguage.ar);
      // Die Reihe der Räume: das Lokal (der erste Raum) steht rechts.
      expect(dir(_k('room-tabs')), TextDirection.rtl);
      expect(
        t.getRect(_k('room-tab-lokal')).left,
        greaterThan(t.getRect(_k('room-tab-gastgarten')).left),
      );
      // Das Raster: Tisch 1 auf (0,0) links von Tisch 2 auf (2,0), obwohl der
      // Bildschirm von rechts liest.
      expect(
        t.getRect(_k('plan-table-1')).right,
        lessThanOrEqualTo(t.getRect(_k('plan-table-2')).left),
      );
      expect(
        t.getRect(_k('plan-table-3')).left,
        greaterThan(t.getRect(_k('plan-table-2')).left),
      );
      // Das Blatt "Tisch wechseln": Tisch 1 steht rechts.
      await _orderOf(t, 5, 940);
      await _tap(t, 'plan-rest-5');
      await _tap(t, 'order-more');
      await _tap(t, 'order-more-move');
      expect(dir(_k('move-table-sheet')), TextDirection.rtl);
      expect(
        t.getRect(_k('move-table-1')).left,
        greaterThan(t.getRect(_k('move-table-2')).left),
      );
      await _closeSheet(t);

      // Einstellungen: das Blatt der Namen läuft von rechts.
      await pumpSettings(t);
      await setSettings(
        t,
        (s) => s.copyWith(
          registerKind: RegisterKind.restaurant,
          language: AppLanguage.ar,
        ),
      );
      await _tap(t, 'room-add');
      expect(dir(_k('room-name-sheet')), TextDirection.rtl);
      expect(
        t.getRect(_k('room-name-lokal')).left,
        greaterThan(t.getRect(_k('room-name-gastgarten')).left),
      );
      await _closeSheet(t);

      // Artikel: das Blatt der Allergene von rechts, die Buchstaben von links.
      await pumpItems(t);
      await setSettings(t, (s) => s.copyWith(language: AppLanguage.ar));
      await openItem(t, 'cola');
      await _tap(t, 'detail-allergens');
      expect(dir(_k('allergen-sheet')), TextDirection.rtl);
      final letter = find.descendant(
        of: _k('allergen-toggle-A'),
        matching: find.text('A'),
      );
      expect(dir(letter), TextDirection.ltr);
      expect(t.takeException(), isNull);
    } finally {
      handle.dispose();
    }
  });
}
