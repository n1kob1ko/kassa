// Die kleinen Punkte aus Stufe 3a (Spec 5.4 Punkte 2, 5, 6, 7, 9 und 10):
// die Rückfrage "Station entfernen", das x der Trennlinie "Nächster Gang",
// das Blatt für Kundendaten, zwei Tests zu Neustart und hängendem Drucker,
// die Stückzahl auf der Kachel und die gewählte Sprachtaste. Punkt 12 ändert
// nur Kommentare.

import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/core/money.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/catalog.dart';
import 'package:kassa/features/kassa/item_tile.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:kassa/ui/language_picker.dart';
import 'package:kassa/ui/menu_text.dart';
import 'package:kassa/ui/outlined_danger_button.dart';
import 'package:kassa/ui/tokens.dart';
import 'package:material_ui/material_ui.dart';

import '../support/cash_pump.dart' show queryRows;
import '../support/fake_devices.dart';
import '../support/invoice_pump.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';
import '../support/settings_pump.dart';
import '../support/station_rig.dart';
import '../support/stations.dart';

Finder _key(String key) => find.byKey(Key(key));

Finder _in(Finder of, String text) =>
    find.descendant(of: of, matching: find.text(text));

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.pumpAndSettle();
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

/// Die Zettel der Bestellung in der Reihenfolge, in der sie entstanden sind.
Future<List<Map<String, Object?>>> _slips(WidgetTester t) => queryRows(
  t,
  'SELECT kind, station, state FROM kitchen_slips ORDER BY rowid',
);

void main() {
  testWidgets('Punkt 2: station-remove-confirm ist umrandet in der '
      'Warnfarbe, nicht gefüllt, und tut dasselbe wie vorher', (t) async {
    await pumpSettings(t);
    await setSettings(t, (s) => withBar(s));
    await _tap(t, 'station-remove-bar');
    final confirm = _key('station-remove-confirm');
    expect(confirm, findsOneWidget);
    // Derselbe Baustein wie "Raum entfernen".
    final button = find.descendant(
      of: confirm,
      matching: find.byType(OutlinedDangerButton),
    );
    expect(button, findsOneWidget);
    final c = KassaColors.of(t.element(confirm));
    final box =
        t
                .widget<Container>(
                  find
                      .descendant(
                        of: button,
                        matching: find.byType(Container),
                      )
                      .first,
                )
                .decoration
            as BoxDecoration;
    expect(box.color, isNull);
    expect(box.border!.top.color, c.red);
    expect(_in(confirm, 'Entfernen'), findsOneWidget);
    expect(t.getSize(confirm).height, greaterThanOrEqualTo(48));
    await _tap(t, 'station-remove-confirm');
    expect(_key('station-block-bar'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Punkt 5: Tipp auf das x 100 ms nach "Nächster Gang" tut '
      'nichts; nach 400 ms entfernt er die Trennlinie', (t) async {
    await pumpRestaurant(
      t,
      extra: [kitchenServiceProvider.overrideWithValue(FakeKitchenService())],
    );
    await setSettings(t, (s) => s.copyWith(coursesEnabled: true));
    await t.tap(_key('table-tile-5'));
    await t.pumpAndSettle();
    await tapItem(t, 'cola');
    await t.pumpAndSettle();
    await t.ensureVisible(_key('next-course'));
    await t.pumpAndSettle();
    await t.tap(_key('next-course'));
    await t.pump(const Duration(milliseconds: 10));
    expect(_key('course-divider-2'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 90));
    await t.tap(_key('course-divider-remove-2'));
    await t.pump();
    expect(_key('course-divider-2'), findsOneWidget);
    expect(cartOf(t).course, 2);

    await t.pump(const Duration(milliseconds: 300));
    await t.pumpAndSettle();
    await t.tap(_key('course-divider-remove-2'));
    await t.pumpAndSettle();
    expect(_key('course-divider-2'), findsNothing);
    expect(cartOf(t).course, 0);
    expect(t.takeException(), isNull);
  });

  testWidgets('Punkt 6: Kundendaten speichern, während ein anderes Blatt '
      'darüber liegt: das obere Blatt bleibt offen', (t) async {
    await openInvoiceKassa(t, ['cola']);
    await _tap(t, 'pay-cash');
    await _tap(t, 'finish-sale');
    await _tap(t, 'invoice-button');
    await _tap(t, 'customer-new');
    expect(_key('customer-form'), findsOneWidget);
    await t.enterText(_key('customer-name'), 'Muster GmbH');
    await t.enterText(_key('customer-address1'), 'Musterweg 1');
    await t.enterText(_key('customer-address2'), '1010 Wien');
    await t.pumpAndSettle();

    // Der Tipp auf "Übernehmen" startet das Speichern; noch bevor es fertig
    // ist, legt sich ein anderes Blatt darüber.
    await t.tap(_key('customer-save'));
    unawaited(
      showDialog<void>(
        context: t.element(_key('customer-form')),
        builder: (_) => const AlertDialog(
          key: Key('other-sheet'),
          content: Text('Anderes Blatt'),
        ),
      ),
    );
    await t.pumpAndSettle();

    // Gespeichert ist es, aber das obere Blatt schließt niemand von außen.
    expect(
      await queryRows(t, 'SELECT name FROM receipt_recipients'),
      [
        {'name': 'Muster GmbH'},
      ],
    );
    expect(_key('other-sheet'), findsOneWidget);
    expect(_key('customer-form'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Punkt 7: Neustart im Imbiss mit offener Bestellung: der '
      'Hinweis und die Bestellung sind da, der Betrag stimmt, nichts druckt '
      'von selbst', (t) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final kitchen = FakeKitchenService();
    await pumpKassa(
      t,
      overrides: [
        ...await memoryOverrides(
          clock: FixedClock(DateTime(2026, 11, 17, 18, 42)),
        ),
        kitchenServiceProvider.overrideWithValue(kitchen),
      ],
    );
    // Im Imbiss steht eine offene Bestellung (etwa nach einem Storno).
    final order = await tableOrder(
      ordersOf(t),
      number: 5,
      staff: await staffOf(t),
    );
    await t.pumpAndSettle();
    // Cola mit Pfand und Teigtaschen.
    final amount = formatEuro(965);
    expect(order.openCents, 965);
    expect(_in(_key('open-orders-notice'), '1 Bestellung ist offen'), findsOne);

    // Neustart: dieselbe Datenbank, eine neue App.
    await pumpKassa(t, sameDatabase: true);
    await t.pumpAndSettle();
    expect(_key('tables-screen'), findsNothing);
    expect(_in(_key('open-orders-notice'), '1 Bestellung ist offen'), findsOne);
    final again = (await ordersOf(t).find(order.id))!;
    expect(again.openCents, order.openCents);
    expect(again.rounds, hasLength(1));
    await _tap(t, 'open-orders-open');
    expect(_key('open-orders-screen'), findsOneWidget);
    expect(_in(_key('table-tile-5'), 'Tisch 5'), findsOneWidget);
    expect(_in(_key('table-tile-5'), amount), findsOneWidget);
    expect(_key('new-counter-order'), findsNothing);
    // Die Kassa liest nur: nichts druckt von selbst.
    expect(kitchen.calls, isEmpty);
    expect(t.takeException(), isNull);
  });

  testWidgets('Punkt 7: der Drucker der Bar hängt: nach dem Neustart zeigt '
      'nur der Zettel der Bar "Küchenbon fehlt: Bar"; der Zettel der Küche '
      'ist gedruckt; nichts druckt doppelt', (t) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final base = await memoryOverrides(
      clock: FixedClock(DateTime(2026, 11, 17, 18, 42)),
    );
    final c = ProviderContainer(overrides: base);
    try {
      final settings = c.read(settingsRepositoryProvider);
      await settings.save(
        StationRig()
            .settings(await settings.current())
            .copyWith(registerKind: RegisterKind.restaurant, tableCount: 12),
      );
    } finally {
      c.dispose();
    }

    // Erster Lauf: die Bar antwortet nie, die Küche druckt.
    final first = StationRig();
    first.bar.hold = Completer<void>();
    await pumpKassa(t, overrides: [...base, ...first.overrides]);
    await _tap(t, 'table-tile-5');
    await tapItem(t, 'cola');
    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();
    await _tap(t, 'place-order');
    expect(_key('tables-screen'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 100));
    // Die Bar antwortet nie: ihr Zettel bleibt offen, ohne Ergebnis.
    expect(first.titles, ['KÜCHE']);
    expect(first.bar.rasters, isEmpty);
    expect(first.kitchen.rasters, hasLength(1));
    expect(await _slips(t), [
      {'kind': 'round', 'station': 'kitchen', 'state': 'printed'},
      {'kind': 'round', 'station': 'bar', 'state': 'pending'},
    ]);

    // Neustart mit Druckern, die antworten.
    final rig = StationRig();
    await pumpKassa(t, overrides: [...base, ...rig.overrides]);
    await t.pumpAndSettle();
    final tile = _key('table-tile-5');
    expect(_in(tile, 'Küchenbon fehlt: Bar'), findsOneWidget);
    expect(find.textContaining('fehlt: Küche'), findsNothing);
    expect(find.textContaining('Bar, Küche'), findsNothing);
    expect(rig.kitchen.log, isEmpty);
    expect(rig.bar.log, isEmpty);
    expect(rig.receipt.log, isEmpty);
    await _tap(t, 'table-tile-5');
    expect(_in(_key('kitchen-missing'), 'Küchenbon fehlt: Bar'), findsOne);
    expect(find.textContaining('Weitere Küchenbons'), findsNothing);
    await _tap(t, 'kitchen-missing-print');
    expect(rig.bar.rasters, hasLength(1));
    expect(rig.kitchen.rasters, isEmpty, reason: 'die Küche druckt nicht noch '
        'einmal');
    expect(rig.titles, ['BAR']);
    expect(_key('kitchen-missing'), findsNothing);
    expect(await _slips(t), [
      {'kind': 'round', 'station': 'kitchen', 'state': 'printed'},
      {'kind': 'round', 'station': 'bar', 'state': 'printed'},
    ]);

    // Noch ein Neustart: nichts fehlt, nichts druckt von selbst.
    final again = StationRig();
    await pumpKassa(t, overrides: [...base, ...again.overrides]);
    await t.pumpAndSettle();
    expect(_in(_key('table-tile-5'), 'Küchenbon fehlt: Bar'), findsNothing);
    expect(find.textContaining('Küchenbon fehlt'), findsNothing);
    expect(again.kitchen.log, isEmpty);
    expect(again.bar.log, isEmpty);
    expect(t.takeException(), isNull);
  });

  /// Wie groß ein Text gezeichnet wird: gezeichnete Breite durch Breite ohne
  /// Verkleinerung (1,0: volle Größe).
  double drawnScale(WidgetTester t, Finder f) =>
      (t.getBottomRight(f).dx - t.getTopLeft(f).dx) / t.getSize(f).width;

  Future<void> pumpTile(
    WidgetTester t,
    Item item, {
    required double width,
    required double height,
    required bool image,
    double scale = 1.3,
    Brightness brightness = Brightness.light,
  }) => pumpApp(
    t,
    Center(
      child: SizedBox(
        width: width,
        height: height,
        child: ItemTile(
          key: Key('item-${item.id}'),
          item: item,
          quantity: 0,
          showImage: image,
          onTap: _noTap,
        ),
      ),
    ),
    textScale: scale,
    brightness: brightness,
    overrides: [menuTextProvider.overrideWithValue((s) => s)],
  );

  const wuerstel = Item(
    id: 'wuerstel',
    name: 'Würstel',
    priceCents: 1250,
    categoryId: 'imbiss',
    taxRate: TaxRate.normal,
    info: '12 Stück',
    position: 1,
  );

  testWidgets('Punkt 9: Stückzahl 12 bei Schrift 1,3 auf der schmalsten '
      'Kachel: der ganze Text steht da, kein "…", in lesbarer Größe, eine '
      'Zeile über dem Preis', (t) async {
    await pumpTile(t, wuerstel, width: 140, height: 90, image: false);
    final extra = find.text('12 Stück');
    expect(extra, findsOneWidget);
    expect(t.widget<Text>(extra).overflow, isNot(TextOverflow.ellipsis));
    expect(t.renderObject<RenderParagraph>(extra).didExceedMaxLines, isFalse);
    expect(drawnScale(t, extra), greaterThanOrEqualTo(0.9));
    // Neben dem Preis ist kein Platz: der Zusatz steht darüber, am Anfang der
    // Zeile wie der Preis.
    final tile = t.getRect(_key('item-wuerstel'));
    final text = Rect.fromPoints(t.getTopLeft(extra), t.getBottomRight(extra));
    final price = t.getRect(find.text(formatEuro(1250)));
    expect(text.bottom, lessThanOrEqualTo(price.top + 1));
    expect(text.left, closeTo(price.left, 1));
    expect(tile.contains(text.topLeft), isTrue);
    expect(tile.contains(text.bottomRight), isTrue);
    expect(t.takeException(), isNull);
  });

  testWidgets('Punkt 9: Zusatz auf allen Kacheln ohne Überlauf und in '
      'lesbarer Größe', (t) async {
    const long = Item(
      id: 'fruehling',
      name: 'Frühlingsrollen mit Gemüse und süßer Sauce',
      priceCents: 590,
      categoryId: 'imbiss',
      taxRate: TaxRate.normal,
      info: '3 Stück',
      tags: {ItemTag.vegan},
      position: 1,
    );
    for (final (item, w, h, image, scale) in [
      (long, 157.0, 157.0, true, 1.3),
      (long, 157.0, 157.0, true, 1.0),
      (long, 140.0, 90.0, false, 1.3),
      (long, 190.0, 90.0, false, 1.0),
      (wuerstel, 157.0, 157.0, true, 1.3),
      (wuerstel, 140.0, 90.0, false, 1.0),
    ]) {
      await pumpTile(t, item, width: w, height: h, image: image, scale: scale);
      final label = '${item.id} $w x $h Bild $image Schrift $scale';
      expect(t.takeException(), isNull, reason: label);
      final extra = find.text(item.info!);
      expect(extra, findsOneWidget, reason: label);
      expect(drawnScale(t, extra), greaterThanOrEqualTo(0.9), reason: label);
      expect(
        t.renderObject<RenderParagraph>(extra).didExceedMaxLines,
        isFalse,
        reason: label,
      );
      // Die Tippfläche ist die Kachel, so groß wie angegeben.
      expect(t.getSize(_key('item-${item.id}')), Size(w, h), reason: label);
    }
  });

  testWidgets('Punkt 10: 1024 x 600, Schrift 1,3: der Name auf der gewählten '
      'Sprachtaste ist so groß wie auf den anderen und hat denselben Rand; '
      'der Haken nimmt ihm nichts', (t) async {
    // Der Rand links und rechts am Namen.
    const padding = KassaTokens.spaceMd;
    for (final width in [620.0, 480.0, 400.0]) {
      final scale = <AppLanguage, Map<bool, double>>{};
      for (final chosen in AppLanguage.values) {
        await pumpApp(
          t,
          Padding(
            padding: const EdgeInsets.all(24),
            child: Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: width,
                child: LanguagePicker(value: chosen, onChanged: (_) {}),
              ),
            ),
          ),
          size: const Size(1024, 600),
          textScale: 1.3,
        );
        for (final l in AppLanguage.values) {
          final name = find.text(l.nativeName);
          (scale[l] ??= {})[l == chosen] = drawnScale(t, name);
          final button = t.getRect(_key('language-${l.name}'));
          final text = Rect.fromPoints(
            t.getTopLeft(name),
            t.getBottomRight(name),
          );
          final reason = '${l.nativeName} gewählt: ${l == chosen}, Breite '
              '$width';
          expect(text.left, greaterThanOrEqualTo(button.left + padding - 0.5),
              reason: reason);
          expect(text.right, lessThanOrEqualTo(button.right - padding + 0.5),
              reason: reason);
          // Der Haken liegt in der Taste und nicht auf dem Namen.
          if (l == chosen) {
            final tick = find.descendant(
              of: _key('language-${l.name}'),
              matching: find.byType(Icon),
            );
            expect(tick, findsOneWidget, reason: reason);
            final mark = t.getRect(tick);
            expect(button.contains(mark.topLeft), isTrue, reason: reason);
            expect(button.contains(mark.bottomRight), isTrue, reason: reason);
            expect(mark.overlaps(text), isFalse, reason: reason);
          }
        }
      }
      for (final l in AppLanguage.values) {
        expect(
          scale[l]![true],
          closeTo(scale[l]![false]!, 0.001),
          reason: '${l.nativeName}: gewählt ${scale[l]![true]}, '
              'sonst ${scale[l]![false]} bei Breite $width',
        );
      }
    }
  });
}

void _noTap() {}
