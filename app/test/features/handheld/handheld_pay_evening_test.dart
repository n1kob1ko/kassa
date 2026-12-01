// Stufe 4b-2a, Task 14 (Spec 8): Kassieren am Handgerät im Ganzen. Die
// Kassa (Tablet quer) und zwei Handgeräte (Telefone hochkant), alle mit
// ihren echten Bildschirmen in einem Test (Muster handheld_evening_test.dart),
// jede App mit eigener Datenbank; die Kassa hat die Verdrahtung der App
// (Bons über SaleService, Beleg, Meine Abrechnung) aus
// handheld_cash_rig.dart. Jeder Schritt ist ein Tipp; geprüft wird, was die
// Leute sehen, dazu die Bons der Kassa. Dazu zwei Tests am einzelnen
// Handgerät: Die Lade bleibt bei einer Zahlung vom Handgerät zu, und
// "Drucken und digital" auf "Bezahlt".

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart' show ReceiptMode;
import 'package:kassa/core/money.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/receipt.dart';
import 'package:kassa/features/close/close_format.dart' show countText;
import 'package:kassa/features/login/pin_screen.dart' show PinCard;
import 'package:kassa/features/orders/tables_screen.dart' show TableTileMark;
import 'package:kassa/remote/client.dart' show LinkPhase;
import 'package:kassa/remote/command.dart';
import 'package:kassa/remote/remote_providers.dart';
import 'package:kassa/ui/primary_button.dart';
import 'package:kassa/ui/qr_view.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/demo_fixtures.dart' as demo;
import '../../support/remote_harness.dart'
    show DevicePane, handheldRun, handheldTick, handheldUntil, pumpDevices;
import 'handheld_cash_rig.dart';

const _kassa = Key('pane-kassa');
const _anna = Key('pane-anna');
const _ben = Key('pane-ben');

String _who(Key pane) => switch (pane) {
  _kassa => 'Kassa',
  _anna => 'Handgerät Anna',
  _ => 'Handgerät Ben',
};

Finder _on(Key pane, Finder f) =>
    find.descendant(of: find.byKey(pane), matching: f);

Finder _k(Key pane, String key) => _on(pane, find.byKey(Key(key)));

/// [text] in dem Widget mit dem Schlüssel [key] an [pane] (auch direkt am
/// Text).
Finder _in(Key pane, String key, String text) => find.descendant(
  of: _k(pane, key),
  matching: find.text(text),
  matchRoot: true,
);

/// Die Uhren laufen ein Stück, dann ruht jede Bewegung.
Future<void> _settle(WidgetTester t, [int ticks = 6]) async {
  for (var i = 0; i < ticks; i++) {
    await handheldTick(t);
  }
  await t.pumpAndSettle();
}

/// Lässt die Uhren laufen, bis [check] gilt.
Future<void> _until(
  WidgetTester t,
  bool Function() check, {
  required String what,
  int steps = 300,
}) async {
  for (var i = 0; i < steps && !check(); i++) {
    await handheldTick(t);
  }
  expect(check(), isTrue, reason: 'kam nicht: $what');
  await t.pumpAndSettle();
}

Future<void> _untilShown(WidgetTester t, Key pane, String key) => _until(
  t,
  () => _k(pane, key).evaluate().isNotEmpty,
  what: '$key an ${_who(pane)}',
);

Future<void> _tap(WidgetTester t, Key pane, String key) async {
  final f = _k(pane, key);
  expect(f, findsOneWidget, reason: '$key an ${_who(pane)}');
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await _settle(t);
}

ProviderContainer _c(WidgetTester t, Key pane) =>
    ProviderScope.containerOf(t.element(find.byKey(pane)));

bool _enabled(WidgetTester t, Key pane, String key) =>
    t.widget<PrimaryButton>(_k(pane, key)).onPressed != null;

/// Tippt Ziffern (und Komma) an dem Gerät [pane].
Future<void> _keys(WidgetTester t, Key pane, String digits) async {
  for (final d in digits.split('')) {
    await t.tap(
      _k(pane, d == ',' ? 'key-comma' : 'key-$d'),
      warnIfMissed: false,
    );
    await t.pump();
  }
  await t.pumpAndSettle();
}

/// Meldet [pin] am Handgerät [pane] an: die Tische stehen.
Future<void> _loginHandheld(WidgetTester t, Key pane, String pin) async {
  await _until(
    t,
    () =>
        _c(t, pane).read(clientStateProvider).phase == LinkPhase.online &&
        _k(pane, 'handheld-pin').evaluate().isNotEmpty,
    what: '${_who(pane)} verbunden',
  );
  await _keys(t, pane, pin);
  await _untilShown(t, pane, 'handheld-tables');
}

/// Der Chef meldet sich an der Kassa an: die Tischübersicht steht.
Future<void> _loginRegister(WidgetTester t) async {
  await _until(
    t,
    () => _on(_kassa, find.byType(PinCard)).evaluate().isNotEmpty,
    what: 'PIN an der Kassa',
  );
  await _keys(t, _kassa, '2222');
  await _untilShown(t, _kassa, 'tables-screen');
}

/// Kassa (mit Bildschirmen) und die Handgeräte [hands] als Container.
Future<(CashRegister, List<DevicePane>)> _devices(
  WidgetTester t, {
  List<Key> hands = const [_anna, _ben],
  ReceiptMode mode = ReceiptMode.digitalOnRequest,
}) async {
  final register = await startCashRegister(t, mode: mode, screens: true);
  final panes = [
    DevicePane(
      key: _kassa,
      container: register.container,
      size: const Size(1280, 800),
    ),
    for (final (i, hand) in hands.indexed)
      DevicePane(
        key: hand,
        container: await cashHandheldContainer(
          t,
          register,
          installId: '${'c${i + 1}' * 15}ab',
        ),
        size: const Size(360, 640),
      ),
  ];
  await pumpDevices(t, panes);
  await _loginRegister(t);
  if (hands.contains(_anna)) await _loginHandheld(t, _anna, '1111');
  if (hands.contains(_ben)) await _loginHandheld(t, _ben, '3333');
  return (register, panes);
}

/// Beendet die Apps, die Container der Handgeräte und die Kassa.
Future<void> _end(
  WidgetTester t,
  CashRegister register,
  List<DevicePane> panes,
) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(milliseconds: 10));
  for (final p in panes) {
    if (!identical(p.container, register.container)) p.container.dispose();
  }
  await t.pump(const Duration(milliseconds: 10));
  await handheldRun(t, register.stop());
}

/// Wählt am Handgerät die Kategorie von [itemId] und tippt den Artikel.
Future<void> _item(WidgetTester t, Key pane, String itemId) async {
  final cat = demo.catalog.item(itemId).categoryId;
  await _tap(t, pane, 'hh-cat-$cat');
  await _tap(t, pane, 'hh-item-$itemId');
}

/// "Bestellen" am Handgerät: danach die Tische mit "Tisch n: bestellt.".
Future<void> _place(WidgetTester t, Key pane, int table) async {
  await _tap(t, pane, 'hh-place');
  await _until(
    t,
    () => _on(pane, find.text('Wird gesendet …')).evaluate().isEmpty &&
        _k(pane, 'handheld-tables').evaluate().isNotEmpty,
    what: 'Tische nach "Bestellen" an ${_who(pane)}',
  );
  expect(_on(pane, find.text('Tisch $table: bestellt.')), findsOneWidget);
}

/// Was man an der Kachel von Tisch [n] liest: Person und Betrag (frei:
/// leer) und Zeichen.
Future<List<String>> _tileView(WidgetTester t, Key pane, int n) async {
  final key = pane == _kassa ? 'table-tile-$n' : 'hh-table-$n';
  final tile = _k(pane, key);
  expect(tile, findsOneWidget, reason: 'Tisch $n an ${_who(pane)}');
  await t.ensureVisible(tile);
  await t.pump();
  final texts = [
    for (final e in find
        .descendant(of: tile, matching: find.byType(Text))
        .evaluate())
      (e.widget as Text).data ?? '',
  ];
  final marks = [
    for (final e in find
        .descendant(of: tile, matching: find.byType(TableTileMark))
        .evaluate())
      (e.widget as TableTileMark).label,
  ];
  return [
    for (final s in texts)
      if (s.contains('€') || ['Anna', 'Ben', 'Chef'].contains(s)) s,
    for (final m in marks) 'Zeichen: $m',
  ]..sort();
}

/// Die offene Bestellung an Tisch [n] in der Datenbank der Kassa.
Future<Order?> _openAt(WidgetTester t, CashRegister r, int n) async {
  for (final o in await handheldRun(t, r.orders.openForHandhelds())) {
    if (o.kind == OrderKind.table && o.number == n) return o;
  }
  return null;
}

/// Tisch [n] an der Kassa und an den Handgeräten [hands]: dieselbe Person,
/// derselbe Betrag; [want] ist, was an der Kassa stehen soll.
Future<void> _tileEverywhere(
  WidgetTester t,
  int n,
  List<String> want, {
  required List<Key> hands,
  required String step,
}) async {
  await _settle(t, 10);
  expect(await _tileView(t, _kassa, n), want, reason: '$step: Kassa');
  for (final pane in hands) {
    for (var i = 0; i < 100; i++) {
      if ((await _tileView(t, pane, n)).join() == want.join()) break;
      await handheldTick(t);
    }
    expect(await _tileView(t, pane, n), want, reason: '$step: ${_who(pane)}');
  }
}

/// Der Wert, den man an [key] am Gerät [pane] liest: der letzte Text dort
/// (in einer Zeile der Abrechnung der Betrag, nach der Beschriftung), ohne
/// die Zeichen der Leserichtung.
String _value(WidgetTester t, Key pane, String key) {
  final texts = [
    for (final e in find
        .descendant(
          of: _k(pane, key),
          matching: find.byType(Text),
          matchRoot: true,
        )
        .evaluate())
      (e.widget as Text).data ?? '',
  ];
  expect(texts, isNotEmpty, reason: '$key an ${_who(pane)}');
  return texts.last.replaceAll(RegExp('[\u2066-\u2069]'), '');
}

/// Die Bons der Kassa, nach Nummer.
Future<List<Receipt>> _sales(WidgetTester t, CashRegister r) =>
    handheldRun(t, r.sales());

/// Auf "Bezahlt" bei "Digital, Druck auf Wunsch": Der Server hat den
/// neuesten Bon, der Code steht da, und die Kassa hört "Code gezeigt".
Future<Receipt> _showCode(WidgetTester t, CashRegister r, Key pane) async {
  final bon = (await _sales(t, r)).last;
  expect(_k(pane, 'hh-paid-qr-wait'), findsOneWidget);
  await handheldRun(t, r.serverHas(bon.id));
  await _untilShown(t, pane, 'hh-paid-qr');
  expect(
    t.widget<QrView>(_k(pane, 'hh-paid-qr')).data,
    '$cashServerUrl/beleg/${bon.publicToken}',
  );
  expect(_on(pane, find.text('Der Gast scannt den Code.')), findsOneWidget);
  await _until(
    t,
    () => r.runner.of<ReceiptShown>().any((s) => s.receiptId == bon.id),
    what: 'Code gezeigt für Bon ${bon.number}',
  );
  return bon;
}

/// Der Chef schließt an der Kassa den Tag ab: Wechselgeld 0 (falls
/// gefragt), das Soll gezählt, 0 in der Lade.
Future<void> _closeDay(WidgetTester t) async {
  await _tap(t, _kassa, 'tab-Abschluss');
  if (_k(_kassa, 'set-float').evaluate().isNotEmpty) {
    await _keys(t, _kassa, '0');
    await _tap(t, _kassa, 'set-float');
  }
  final expected = t.widget<Text>(_k(_kassa, 'expected-cash')).data!;
  await _keys(t, _kassa, expected.replaceAll(RegExp(r'[^0-9,]'), ''));
  await _tap(t, _kassa, 'count-next');
  await _keys(t, _kassa, '0');
  await _tap(t, _kassa, 'close-day');
  expect(_on(_kassa, find.text('Der Tag ist abgeschlossen.')), findsOneWidget);
}

/// Die offene Bestellung an Tisch 5 am Handgerät [pane]: "Zahlen",
/// "Getrennt"; danach steht "Getrennt".
Future<void> _toSplit(WidgetTester t, Key pane) async {
  await _tap(t, pane, 'hh-table-5');
  await _tap(t, pane, 'hh-pay');
  await _tap(t, pane, 'hh-pay-split');
  expect(_k(pane, 'hh-split'), findsOneWidget);
}

/// "Abschließen" auf "Bar", bis "Bezahlt" steht.
Future<void> _finish(WidgetTester t, Key pane) async {
  expect(_enabled(t, pane, 'hh-cash-done'), isTrue);
  await t.tap(_k(pane, 'hh-cash-done'));
  await t.pump();
  await _untilShown(t, pane, 'hh-paid');
}

void main() {
  testWidgets(
    'ein Abend mit Bildschirmen: Anna bestellt Tisch 5 am Handgerät, '
    'kassiert getrennt (zwei Bons), zeigt den Code; der Chef sieht an der '
    'Kassa den Tisch frei werden und die Bons unter "Bons" mit Annas Namen; '
    'Tagesabschluss stimmt mit Annas Abrechnung',
    (t) async {
      final (r, panes) = await _devices(t);
      const hands = [_anna, _ben];
      await _tileEverywhere(t, 5, const [], hands: hands, step: 'Beginn');

      // Anna bestellt an Tisch 5: Teigtaschen und zwei Pommes (14,30 €).
      await _tap(t, _anna, 'hh-table-5');
      await _item(t, _anna, 'teigtaschen');
      await _item(t, _anna, 'pommes');
      await _item(t, _anna, 'pommes');
      await _place(t, _anna, 5);
      final order = (await _openAt(t, r, 5))!;
      expect(order.ownerName, 'Anna');
      expect(order.openCents, 1430);
      await _tileEverywhere(
        t,
        5,
        ['14,30 €', 'Anna']..sort(),
        hands: hands,
        step: 'Anna bestellt',
      );
      String line(String itemId) =>
          order.lines.firstWhere((l) => l.snapshot.itemId == itemId).id;

      // Erster Bon: die Teigtaschen, 10 € gegeben.
      await _toSplit(t, _anna);
      await _tap(t, _anna, 'hh-split-line-${line('teigtaschen')}');
      expect(_in(_anna, 'hh-split-total', '6,50 €'), findsOneWidget);
      await _tap(t, _anna, 'hh-split-next');
      expect(_in(_anna, 'hh-cash-due', '6,50 €'), findsOneWidget);
      await _tap(t, _anna, 'hh-cash-suggest-1000');
      expect(_in(_anna, 'hh-cash-change', '3,50 €'), findsOneWidget);
      await _finish(t, _anna);
      expect(_in(_anna, 'hh-paid-change', '3,50 €'), findsOneWidget);
      final first = await _showCode(t, r, _anna);
      expect(
        _on(_anna, find.text('Tisch 5 · Bon ${first.number}')),
        findsOneWidget,
      );
      // An der Kassa ist Tisch 5 noch mit dem Rest offen.
      await _tileEverywhere(
        t,
        5,
        ['7,80 €', 'Anna']..sort(),
        hands: const [_ben],
        step: 'erster Bon',
      );

      // "Fertig": zurück zu "Getrennt" mit den zwei Pommes.
      await _tap(t, _anna, 'hh-paid-done');
      expect(_k(_anna, 'hh-split'), findsOneWidget);
      expect(_k(_anna, 'hh-split-line-${line('teigtaschen')}'), findsNothing);
      await _tap(t, _anna, 'hh-split-line-${line('pommes')}');
      await _tap(t, _anna, 'hh-split-line-${line('pommes')}');
      expect(_in(_anna, 'hh-split-total', '7,80 €'), findsOneWidget);
      await _tap(t, _anna, 'hh-split-next');
      // Zu Beginn "Passend".
      expect(_in(_anna, 'hh-cash-given', '7,80 €'), findsOneWidget);
      await _finish(t, _anna);
      expect(_in(_anna, 'hh-paid-change', '0,00 €'), findsOneWidget);
      final second = await _showCode(t, r, _anna);
      await _tap(t, _anna, 'hh-paid-done');
      await _untilShown(t, _anna, 'handheld-tables');
      expect(_on(_anna, find.text('Tisch 5: bezahlt.')), findsOneWidget);

      // Der Chef sieht Tisch 5 frei, an beiden Handgeräten ebenso.
      await _tileEverywhere(t, 5, const [], hands: hands, step: 'bezahlt');
      expect(
        (await handheldRun(t, r.orders.find(order.id)))!.state,
        OrderState.closed,
      );

      // Zwei Bons, beide von Anna, aus Tisch 5; keiner doppelt.
      final bons = await _sales(t, r);
      expect([for (final b in bons) b.id], [first.id, second.id]);
      expect([for (final b in bons) b.totalCents], [650, 780]);
      expect([for (final b in bons) b.staffName], ['Anna', 'Anna']);
      expect(r.runner.of<PayCash>(), hasLength(2));

      // Unter "Bons" an der Kassa: beide, je "Boniert von Anna".
      await _tap(t, _kassa, 'tab-Bons');
      for (final b in bons) {
        await _tap(t, _kassa, 'receipt-${b.number}');
        expect(
          _on(_kassa, find.text('Boniert von Anna')),
          findsOneWidget,
          reason: 'Bon ${b.number}',
        );
        expect(
          _in(_kassa, 'receipt-${b.number}', formatEuro(b.totalCents)),
          findsOneWidget,
        );
      }

      // Annas Abrechnung am Handgerät: zwei Bons, 14,30 € bar.
      await _tap(t, _anna, 'hh-me');
      await _untilShown(t, _anna, 'hh-settlement-receipts');
      expect(_in(_anna, 'hh-settlement-receipts', '2'), findsOneWidget);
      expect(_in(_anna, 'hh-settlement-cash', '14,30 €'), findsOneWidget);
      expect(_in(_anna, 'hh-settlement-cash-due', '14,30 €'), findsOneWidget);
      // Was Anna liest, für den Vergleich mit dem Abschluss der Kassa.
      final annaBons = _value(t, _anna, 'hh-settlement-receipts');
      final annaCash = _value(t, _anna, 'hh-settlement-cash');
      final annaDue = _value(t, _anna, 'hh-settlement-cash-due-amount');
      await _tap(t, _anna, 'hh-settlement-back');

      // Die Lade ging bei keinem der zwei Bons auf.
      expect(r.receiptPrinter.drawerOpened, 0);

      // Der Tagesabschluss an der Kassa: dieselben Zahlen.
      await _closeDay(t);
      final day = (await handheldRun(
        t,
        r.container.read(dayRepositoryProvider).lastClosedSummary(),
      ))!;
      expect(day.receiptCount, 2);
      expect(day.revenueCents, 1430);
      expect(day.cashRevenueCents, 1430);
      expect(day.expectedCashCents, 1430);
      expect(day.openOrderCount, 0);
      // Annas Abrechnung und der Abschluss der Kassa: dieselben Zahlen
      // (Wechselgeld 0, kein Trinkgeld: "Bar abzugeben" ist das Soll).
      expect(annaBons, countText(day.receiptCount));
      expect(annaCash, formatEuro(day.cashRevenueCents));
      expect(annaDue, formatEuro(day.expectedCashCents));
      expect(t.takeException(), isNull);
      await _end(t, r, panes);
    },
  );

  testWidgets(
    'der Chef zählt die Lade, Anna tippt "Bar abschließen": der Satz zum '
    'Tagesabschluss; nach dem Schließen des Blatts bucht derselbe Tipp',
    (t) async {
      final (r, panes) = await _devices(
        t,
        hands: const [_anna],
        mode: ReceiptMode.alwaysPrint,
      );
      // Ein Bon an der Kassa öffnet den Tag; Tisch 5 gehört Anna.
      await handheldRun(
        t,
        r.placeAtRegister(
          orderId: 'tisch-5',
          number: 5,
          lines: Cart.empty().add(demo.teigtaschen),
        ),
      );
      await _settle(t, 10);

      // Der Chef öffnet "Abschluss" und zählt die Lade.
      await _tap(t, _kassa, 'tab-Abschluss');
      if (_k(_kassa, 'set-float').evaluate().isNotEmpty) {
        await _keys(t, _kassa, '0');
        await _tap(t, _kassa, 'set-float');
      }
      expect(_k(_kassa, 'expected-cash'), findsOneWidget);
      expect(r.container.read(drawerCountingProvider), isTrue);

      // Anna: Tisch 5, "Zahlen" (ein Stück: gleich "Bar"), "Abschließen".
      await _tap(t, _anna, 'hh-table-5');
      await _tap(t, _anna, 'hh-pay');
      expect(_k(_anna, 'hh-cash'), findsOneWidget);
      await _tap(t, _anna, 'hh-cash-suggest-1000');
      await t.tap(_k(_anna, 'hh-cash-done'));
      await t.pump();
      await _until(
        t,
        () => _k(_anna, 'hh-cash-message').evaluate().isNotEmpty,
        what: 'Satz zum Tagesabschluss',
      );
      expect(
        _in(
          _anna,
          'hh-cash-message',
          'Die Kassa macht gerade den Tagesabschluss. Bitte kurz warten.',
        ),
        findsOneWidget,
      );
      expect(_k(_anna, 'hh-cash'), findsOneWidget);
      expect(_in(_anna, 'hh-cash-given', '10,00 €'), findsOneWidget);
      expect(await _sales(t, r), isEmpty);
      expect(r.runner.of<PayCash>(), hasLength(1));

      // Der Chef schließt das Blatt (geht zur Kassa); derselbe Tipp bucht.
      await _tap(t, _kassa, 'tab-Kassa');
      expect(r.container.read(drawerCountingProvider), isFalse);
      expect(_enabled(t, _anna, 'hh-cash-done'), isTrue);
      await _finish(t, _anna);
      expect(_in(_anna, 'hh-paid-change', '3,50 €'), findsOneWidget);
      final bons = await _sales(t, r);
      expect(bons, hasLength(1));
      expect(bons.single.totalCents, 650);
      expect(r.runner.of<PayCash>(), hasLength(2));
      await _tap(t, _anna, 'hh-paid-done');
      await _untilShown(t, _anna, 'handheld-tables');
      await _tileEverywhere(
        t,
        5,
        const [],
        hands: const [_anna],
        step: 'bezahlt',
      );
      expect(t.takeException(), isNull);
      await _end(t, r, panes);
    },
  );

  testWidgets(
    'WLAN weg mitten in "Bar abschließen" und wieder da: genau ein Bon, das '
    'Rückgeld steht in der Zeile',
    (t) async {
      final (r, panes) = await _devices(
        t,
        hands: const [_anna],
        mode: ReceiptMode.alwaysPrint,
      );
      await handheldRun(
        t,
        r.placeAtRegister(
          orderId: 'tisch-5',
          number: 5,
          lines: Cart.empty().add(demo.teigtaschen),
        ),
      );
      await _settle(t, 10);
      await _tap(t, _anna, 'hh-table-5');
      await _tap(t, _anna, 'hh-pay');
      await _tap(t, _anna, 'hh-cash-suggest-1000');

      // Die Kassa bucht; gleich danach ist das WLAN weg (die Antwort geht
      // verloren, keine neue Verbindung kommt an).
      r.runner.afterRun = (_, _) async => r.cut();
      await t.tap(_k(_anna, 'hh-cash-done'));
      await t.pump();
      await _untilShown(t, _anna, 'handheld-tables');
      final open = _c(t, _anna).read(handheldPaymentsProvider).open.value;
      expect(open, hasLength(1));
      final row = 'hh-pay-line-${open.single.receiptId}';
      expect(
        _in(
          _anna,
          row,
          'Tisch 5: Ob die Zahlung gebucht ist, zeigt sich, sobald die Kassa '
          'antwortet.',
        ),
        findsOneWidget,
      );
      expect(await _sales(t, r), hasLength(1));

      // Das WLAN ist wieder da: die Nachfrage zeigt den Bon.
      r.reachable = true;
      await _until(
        t,
        () => _in(_anna, row, 'Tisch 5: bezahlt. Rückgeld 3,50 €')
            .evaluate()
            .isNotEmpty,
        what: 'Zeile "bezahlt"',
        steps: 600,
      );
      await _tap(t, _anna, 'hh-pay-line-show');
      expect(_in(_anna, 'hh-paid-change', '3,50 €'), findsOneWidget);
      await _tap(t, _anna, 'hh-paid-done');
      expect(_k(_anna, row), findsNothing);
      await _tileEverywhere(
        t,
        5,
        const [],
        hands: const [_anna],
        step: 'nach dem WLAN',
      );
      final bons = await _sales(t, r);
      expect(bons, hasLength(1));
      expect(bons.single.totalCents, 650);
      expect(r.runner.of<PayCash>(), hasLength(1));
      expect(t.takeException(), isNull);
      await _end(t, r, panes);
    },
  );

  for (final mode in ReceiptMode.values) {
    testWidgets(
      'Lade bleibt zu: eine Zahlung vom Handgerät öffnet die Lade an der '
      'Kassa nie (${mode.name})',
      (t) async {
        final register = await startCashRegister(t, mode: mode);
        await handheldRun(
          t,
          register.placeAtRegister(
            orderId: 'tisch-5',
            number: 5,
            lines: Cart.empty().add(demo.teigtaschen).add(demo.cola),
          ),
        );
        await startCashHandheld(t, register);
        Finder k(String key) => find.byKey(Key(key));
        Future<void> tap(String key) async {
          await t.ensureVisible(k(key));
          await t.pump();
          await t.tap(k(key));
          for (var i = 0; i < 10; i++) {
            await handheldTick(t);
          }
          await t.pump();
        }

        await tap('hh-table-5');
        await tap('hh-pay');
        await tap('hh-pay-all');
        await tap('hh-cash-suggest-1000');
        await t.tap(k('hh-cash-done'));
        await handheldUntil(t, k('hh-paid'), steps: 400);
        final bon = (await handheldRun(t, register.sales())).single;
        if (mode == ReceiptMode.digitalOnRequest) {
          // Der Kellner lässt drucken.
          await handheldUntil(t, k('hh-paid-print'));
          await tap('hh-paid-print');
        }
        for (var i = 0; i < 200; i++) {
          await handheldTick(t);
        }
        // Gedruckt ist der Bon (bei jedem Wert von "Kundenbon"), die Lade
        // nicht.
        expect(register.receiptPrinter.printed, [bon.id]);
        expect(register.receiptPrinter.log, ['print:${bon.id}']);
        expect(register.receiptPrinter.drawerOpened, 0);
        await tap('hh-paid-done');
        expect(t.takeException(), isNull);
        await endCashApp(t, register);
      },
    );
  }

  testWidgets(
    '"Drucken und digital" auf "Bezahlt": hh-paid-printing und der Code; '
    'kommt der Code nach fünf Sekunden nicht, verschwindet der Platzhalter, '
    'und das Handgerät lässt nichts zusätzlich drucken',
    (t) async {
      Finder k(String key) => find.byKey(Key(key));
      Finder inKey(String key, String text) =>
          find.descendant(of: k(key), matching: find.text(text), matchRoot: true);
      Future<void> ticks(int n) async {
        for (var i = 0; i < n; i++) {
          await handheldTick(t);
        }
        await t.pump();
      }

      Future<CashRegister> pay() async {
        final register = await startCashRegister(
          t,
          mode: ReceiptMode.printAndDigital,
        );
        await handheldRun(
          t,
          register.placeAtRegister(
            orderId: 'tisch-5',
            number: 5,
            lines: Cart.empty().add(demo.teigtaschen),
          ),
        );
        await startCashHandheld(t, register);
        await t.tap(k('hh-table-5'));
        await ticks(10);
        await t.tap(k('hh-pay'));
        await ticks(10);
        await t.tap(k('hh-cash-suggest-1000'));
        await t.pump();
        await t.tap(k('hh-cash-done'));
        await handheldUntil(t, k('hh-paid'), steps: 400);
        await t.pump();
        return register;
      }

      // Der Server hat den Bon: der Satz zum Druck und der Code.
      var register = await pay();
      var bon = (await handheldRun(t, register.sales())).single;
      expect(
        inKey('hh-paid-printing', 'Der Bon wird an der Kassa gedruckt.'),
        findsOneWidget,
      );
      expect(k('hh-paid-qr-wait'), findsOneWidget);
      await handheldRun(t, register.serverHas(bon.id));
      await handheldUntil(t, k('hh-paid-qr'));
      await t.pump();
      expect(
        t.widget<QrView>(k('hh-paid-qr')).data,
        '$cashServerUrl/beleg/${bon.publicToken}',
      );
      expect(
        inKey('hh-paid-printing', 'Der Bon wird an der Kassa gedruckt.'),
        findsOneWidget,
      );
      expect(k('hh-paid-qr-wait'), findsNothing);
      expect(k('hh-paid-print'), findsNothing);
      await ticks(200);
      expect(register.receiptPrinter.printed, [bon.id]);
      expect(register.runner.of<PrintReceipt>(), isEmpty);
      expect(t.takeException(), isNull);
      await endCashApp(t, register);

      // Der Server bekommt den Bon nicht: nach fünf Sekunden ist der
      // Platzhalter weg, der Satz zum Druck bleibt, kein zweiter Druck.
      register = await pay();
      bon = (await handheldRun(t, register.sales())).single;
      expect(k('hh-paid-qr-wait'), findsOneWidget);
      await ticks(80);
      expect(k('hh-paid-qr-wait'), findsOneWidget);
      await ticks(40);
      expect(k('hh-paid-qr-wait'), findsNothing);
      expect(k('hh-paid-qr'), findsNothing);
      expect(
        inKey('hh-paid-printing', 'Der Bon wird an der Kassa gedruckt.'),
        findsOneWidget,
      );
      expect(
        find.text('Kein Internet. Der Bon wird an der Kassa gedruckt.'),
        findsNothing,
      );
      expect(k('hh-paid-print'), findsNothing);
      await ticks(500);
      expect(register.runner.of<PrintReceipt>(), isEmpty);
      expect(register.receiptPrinter.printed, [bon.id]);
      expect(register.receiptPrinter.drawerOpened, 0);
      expect(t.takeException(), isNull);
      await endCashApp(t, register);
    },
  );
}
