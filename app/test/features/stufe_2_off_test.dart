// Steht die Kassa auf "Imbiss" (die Vorgabe), ist kein Tipp und kein
// Bildschirm anders als in 1.12.0, auch mit allen Schaltern der Stufen 1a und
// 1b an. Der Test nennt schon jetzt alle Schlüssel, die die Aufgaben der
// Restaurant-Funktionen dazubringen, und bleibt in jeder späteren Aufgabe
// grün. Er legt keine neuen Vorlagen an: Er vergleicht mit den vorhandenen
// Bildern und Textvorlagen.

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/devices/card_terminal.dart';
import 'package:kassa/devices/kitchen_ticket_image.dart';
import 'package:kassa/devices/mono_image.dart';
import 'package:kassa/domain/feature_access.dart';
import 'package:kassa/domain/kitchen_ticket.dart';
import 'package:kassa/domain/receipt_layout.dart';
import 'package:kassa/features/login/session.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/receipt_layout_test.dart' as bon;
import '../domain/report_layout_test.dart' as report;
import '../support/cash_pump.dart';
import '../support/fake_devices.dart';
import '../support/kassa_pump.dart';
import '../support/pump.dart';
import '../support/sales.dart' show cart;

const _newKeys = [
  'tables-screen',
  'table-tile-1',
  'instant-sale',
  'new-counter-order',
  'order-header',
  'back-to-tables',
  'ordered-lines',
  'place-order',
  'pay-order',
  'order-more-button',
  'kitchen-missing',
  'pay-choice',
  'split-screen',
  'next-bill',
  'receipt-order-name',
  'bons-tab-orders',
  'close-open-orders',
  'close-cancelled-before',
];

void _expectNoNewKey(String where) {
  for (final k in _newKeys) {
    expect(find.byKey(Key(k)), findsNothing, reason: '$where: $k');
  }
}

Future<void> _expectImbiss(WidgetTester t) async {
  final s = await containerOf(t).read(settingsRepositoryProvider).current();
  expect(s.registerKind, RegisterKind.imbiss);
}

/// Kassa mit gefülltem Bon, bar verkauft, "Verkauf fertig", Bons,
/// Bon-Detail und Abschluss: überall keiner der neuen Schlüssel.
Future<void> _sellAndLook(WidgetTester t) async {
  await _expectImbiss(t);
  await tapItem(t, 'cola');
  await tapItem(t, 'teigtaschen');
  await t.pumpAndSettle();
  _expectNoNewKey('Kassa');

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

  // Der Abschluss gehört dem Chef.
  if (containerOf(t).read(sessionProvider)!.isChef) {
    await t.tap(find.byKey(const Key('tab-Abschluss')));
    await t.pumpAndSettle();
    _expectNoNewKey('Abschluss');
  }
}

Future<void> _payByCardAndLook(WidgetTester t) async {
  await tapItem(t, 'cola');
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('pay-card')));
  await t.pump();
  _expectNoNewKey('Karte');
  await t.pump(const Duration(seconds: 3));
  await t.pumpAndSettle();
  _expectNoNewKey('Karte bezahlt');
}

/// Das Bild nach der Schwelle zurück in Farbe, wie im Bildvergleich des
/// Küchenbons.
Future<ui.Image> _toImage(MonoImage mono) async {
  final rgba = Uint8List(mono.width * mono.height * 4);
  for (var y = 0; y < mono.height; y++) {
    for (var x = 0; x < mono.width; x++) {
      final v = mono.at(x, y) ? 0 : 255;
      final i = (y * mono.width + x) * 4;
      rgba
        ..[i] = v
        ..[i + 1] = v
        ..[i + 2] = v
        ..[i + 3] = 255;
    }
  }
  final buffer = await ui.ImmutableBuffer.fromUint8List(rgba);
  final descriptor = ui.ImageDescriptor.raw(
    buffer,
    width: mono.width,
    height: mono.height,
    pixelFormat: ui.PixelFormat.rgba8888,
  );
  final codec = await descriptor.instantiateCodec();
  return (await codec.getNextFrame()).image;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBundledFonts);

  testWidgets('Imbiss: Kassa, Bezahlen bar, Verkauf fertig, Bons, Bon-Detail, '
      'Abschluss: kein neuer Schlüssel', (t) async {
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
    await _expectImbiss(t);
    await _payByCardAndLook(t);
  });

  testWidgets('Imbiss mit allen Schaltern aus 1a und 1b an: kein neuer '
      'Schlüssel', (t) async {
    await pumpKassa(t, pin: '4711');
    await setSettings(
      t,
      (s) => s.copyWith(
        splitPaymentEnabled: true,
        cardTipEnabled: true,
        discountAccess: FeatureAccess.all,
        openAmountAccess: FeatureAccess.all,
        depositReturnAccess: FeatureAccess.all,
        voucherEnabled: true,
        invoiceEnabled: true,
      ),
    );
    await _sellAndLook(t);
  });

  test(
    'Imbiss: gedruckter Bon, Küchenbon, Tagesabschluss und '
    'Monatsabrechnung sind Byte für Byte wie die Vorlagen aus 1.12.0',
    () async {
      // Tagesabschluss und Monatsabrechnung: die Textvorlagen der Entwürfe.
      expect(report.texts(report.day(report.daySample())), report.daySlip42);
      expect(
        report.texts(report.period(report.monthSample())),
        report.monthSlip42,
      );

      // Bon: die Zeilen des Barbons aus den Tests der Bon-Gestaltung.
      final r = await bon.saleOf(cart, given: 2000);
      final lines = bon.texts(layoutReceipt(r, bon.business));
      expect(
        lines,
        containsAllInOrder([
          bon.row('SUMME EUR', '18,20'),
          bon.row('Bar', '18,20'),
          bon.row('Gegeben', '20,00'),
          bon.row('Rückgeld', '1,80'),
          'Danke und bis bald!',
          'TESTBON',
          'Keine gültige Rechnung',
        ]),
      );
      expect(
        lines.any((x) => x.contains('Tisch') || x.contains('Theke')),
        isFalse,
      );
    },
  );

  test('Imbiss: Küchenbon ist Punkt für Punkt das Bild aus 1.12.0', () async {
    {
      final mono = await renderKitchenTicket(
        KitchenTicket(
          language: AppLanguage.de,
          kind: KitchenTicketKind.order,
          title: 'KÜCHE',
          number: 128,
          time: DateTime(2026, 11, 26, 14, 32),
          staffName: 'Ayşe',
          lines: const [
            KitchenLine(
              quantity: 2,
              name: 'Huhn Bowl',
              info: 'scharf',
              options: ['XXL', 'Nudeln'],
            ),
            KitchenLine(
              quantity: 1,
              name: 'Gemüse Bowl mit Erdnusssauce und Sesam',
            ),
            KitchenLine(quantity: 12, name: 'Teigtaschen'),
          ],
        ),
        widthDots: 576,
      );
      final image = await _toImage(mono);
      await expectLater(
        image,
        matchesGoldenFile('../golden/goldens/kuechenbon_de_576.png'),
      );
      image.dispose();
    }
  });
}
