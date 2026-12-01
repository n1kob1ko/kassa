// Stufe 4b-2a, Task 14 (Spec 8): die Bildschirme zum Kassieren am
// Handgerät auf einem kleinen Telefon (360 x 640). Ein Rundgang geht der
// Reihe nach durch die Zeilen über den Tischen, "Zahlen" im Balken, die
// Wahl "Alles oder getrennt", "Getrennt", "Bar", "Bezahlt" und "Meine
// Abrechnung", gegen eine echte Kassa, die bar kassiert
// (handheld_cash_rig.dart). An jedem Bild prüft ein Test etwas anderes:
// Tippflächen in fünf Sprachen bei Schrift 1,3 (auch gesperrte), nichts
// läuft über, Haupttaste und Rückgeld ganz im Bild; Vorlesetexte; Arabisch;
// weniger Bewegung.

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/handheld_payment_repository.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/handheld/handheld_home.dart';
import 'package:kassa/remote/client.dart' show LinkPhase;
import 'package:kassa/remote/remote_providers.dart';
import 'package:kassa/ui/pressable.dart';
import 'package:kassa/ui/tokens.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/demo_fixtures.dart' as demo;
import '../../support/l10n_check.dart' show checkScreen;
import '../../support/remote_harness.dart'
    show handheldRun, handheldTick, handheldUntil;
import 'handheld_cash_rig.dart';

const _phone = Size(360, 640);

Finder _key(String k) => find.byKey(Key(k));

/// Zwei Gemüse Bowl mit Reis (je 9,20 €) und Teigtaschen (6,50 €): drei
/// offene Stück, 24,90 €.
Cart _threePieces() => const Cart.empty()
    .add(
      demo.catalog.item('gemuese-bowl'),
      options: [demo.normal, demo.reis],
      lineId: 'bowl',
    )
    .setQuantity('bowl', 2)
    .add(demo.teigtaschen);

/// Eine festgehaltene Zahlung an Tisch [table] von Anna (für die Zeilen
/// über den Tischen).
HandheldPaymentRecord _record(CashRegister r, int table) =>
    HandheldPaymentRecord(
      receiptId: 'bon-$table',
      commandId: 'auftrag-$table',
      orderId: 'frueher-$table',
      orderKind: OrderKind.table,
      orderNumber: table,
      units: const [(lineId: 'bowl', quantity: 2)],
      dueCents: 1840,
      givenCents: 2000,
      staffId: r.anna.id,
      sentAt: DateTime(2026, 12, 1, 16, table),
      state: HandheldPaymentState.sent,
    );

Map<String, dynamic> _paidAnswer(int number) => {
  'number': number,
  'totalCents': 1840,
  'givenCents': 2000,
  'changeCents': 160,
  'mode': 'alwaysPrint',
  'printing': true,
  'printer': true,
  'orderOpen': false,
};

/// Mit weniger Bewegung: nach jedem Bild darf keine Animation mehr laufen.
bool _noMotion = false;

/// Wo eine Animation lief, obwohl [_noMotion] gilt.
final _moving = <String>[];

void _expectStill(WidgetTester t, String where) {
  if (_noMotion && t.binding.transientCallbackCount > 0) _moving.add(where);
}

/// Die Uhren laufen ein Stück (Antworten der Kassa kommen an), dann ruht
/// jede Bewegung.
Future<void> _settle(WidgetTester t, [String where = '']) async {
  for (var i = 0; i < 10; i++) {
    await handheldTick(t);
    _expectStill(t, '$where (Schritt $i)');
  }
  await t.pumpAndSettle(
    const Duration(milliseconds: 100),
    EnginePhase.sendSemanticsUpdate,
  );
}

/// Ein Tipp auf [key]. Mit weniger Bewegung steht nach genau einem Bild
/// alles still, und nach dem zweiten steht [next] da, ohne [gone].
Future<void> _tap(
  WidgetTester t,
  String key, {
  String? next,
  String? gone,
}) async {
  await t.ensureVisible(_key(key));
  await _settle(t, 'vor $key');
  await t.tap(_key(key));
  await t.pump();
  _expectStill(t, 'Tipp auf $key');
  if (_noMotion && next != null) {
    await t.pump();
    _expectStill(t, 'Bild nach $key');
    if (_key(next).evaluate().isEmpty) _moving.add('$next fehlt nach $key');
    if (gone != null && _key(gone).evaluate().isNotEmpty) {
      _moving.add('$gone steht noch nach $key');
    }
  }
  await _settle(t, 'nach $key');
}

/// Ein Bild des Rundgangs ist offen; [screen] nennt es.
typedef _Check = Future<void> Function(String screen);

/// Die Bilder in der Reihenfolge von [_tour].
const _allScreens = [
  'Tische mit Zeilen',
  'Tische mit allen Zeilen',
  'Bezahlt aus der Zeile',
  'Bestellung mit Zahlen',
  'Wahl',
  'Getrennt ohne Auswahl',
  'Getrennt',
  'Bar mit zu wenig',
  'Bar',
  'Bar ohne Verbindung',
  'Bezahlt wartet auf den Code',
  'Bezahlt mit Code',
  'Bezahlt druckt',
  'Getrennt mit dem Rest',
  'Abrechnung',
  'Abrechnung gedruckt',
  'Abrechnung ohne Verbindung',
];

/// Startet Kassa ("Digital, Druck auf Wunsch", Bondrucker) mit Tisch 5
/// (Anna, drei Stück) und das Handgerät mit vier festgehaltenen Zahlungen
/// (im Zweifel, bezahlt, nicht bezahlt, nachsehen); Anna kassiert Tisch 5
/// getrennt und öffnet ihre Abrechnung. An jedem Bild [check].
Future<void> _tour(
  WidgetTester t,
  _Check check, {
  AppLanguage? lang,
  double textScale = 1.0,
  Brightness brightness = Brightness.light,
}) async {
  final r = await startCashRegister(t, mode: ReceiptMode.digitalOnRequest);
  await handheldRun(
    t,
    r.placeAtRegister(orderId: 'tisch-5', number: 5, lines: _threePieces()),
  );
  final app = await CashHandheldApp.pair(t, r, language: lang);
  await app.seed(_record(r, 7));
  await app.seed(
    _record(r, 8),
    state: HandheldPaymentState.paid,
    answer: _paidAnswer(1041),
  );
  await app.seed(_record(r, 9), state: HandheldPaymentState.notPaid);
  await app.seed(_record(r, 10), state: HandheldPaymentState.check);
  // Die festgehaltenen Zahlungen bleiben, wie sie sind.
  app.muted = true;
  await app.start(textScale: textScale, brightness: brightness);
  await app.login();
  await _settle(t);
  expect(_key('hh-pay-line-more'), findsOneWidget);
  await check('Tische mit Zeilen');
  await _tap(t, 'hh-pay-line-more');
  expect(_key('hh-pay-line-bon-10'), findsOneWidget);
  await check('Tische mit allen Zeilen');
  // "Beleg zeigen" an der bezahlten Zahlung (Bon 1041).
  await _tap(t, 'hh-pay-line-show', next: 'hh-paid', gone: 'handheld-tables');
  expect(find.textContaining('1041'), findsOneWidget);
  await check('Bezahlt aus der Zeile');
  await _tap(t, 'hh-paid-done', next: 'handheld-tables', gone: 'hh-paid');

  await _tap(t, 'hh-table-5', next: 'handheld-order', gone: 'handheld-tables');
  expect(_key('hh-pay'), findsOneWidget);
  await check('Bestellung mit Zahlen');
  await _tap(t, 'hh-pay', next: 'hh-pay-choice', gone: 'hh-order-open');
  await check('Wahl');
  await _tap(t, 'hh-pay-split', next: 'hh-split', gone: 'hh-pay-choice');
  await check('Getrennt ohne Auswahl');
  final order = (await handheldRun(t, r.orders.find('tisch-5')))!;
  final bowl = order.lines
      .firstWhere((l) => l.snapshot.itemId == 'gemuese-bowl')
      .id;
  await _tap(t, 'hh-split-line-$bowl');
  await _tap(t, 'hh-split-line-$bowl');
  expect(_key('hh-split-less-$bowl'), findsOneWidget);
  await check('Getrennt');

  await _tap(t, 'hh-split-next', next: 'hh-cash', gone: 'hh-split');
  await _tap(t, 'hh-key-1');
  expect(_key('hh-cash-change'), findsOneWidget);
  await check('Bar mit zu wenig');
  await _tap(t, 'hh-cash-suggest-2000');
  await check('Bar');

  // Die Verbindung reißt und kommt wieder.
  r.cut();
  for (var i = 0; i < 200; i++) {
    if (cashContainer(t).read(clientStateProvider).phase != LinkPhase.online) {
      break;
    }
    await handheldTick(t);
  }
  await _settle(t);
  await check('Bar ohne Verbindung');
  r.reachable = true;
  for (var i = 0; i < 400; i++) {
    if (cashContainer(t).read(clientStateProvider).phase == LinkPhase.online) {
      break;
    }
    await handheldTick(t);
  }
  await _settle(t);

  await t.tap(_key('hh-cash-done'));
  await t.pump();
  await handheldUntil(t, _key('hh-paid'), steps: 400);
  await _settle(t);
  expect(_key('hh-paid-qr-wait'), findsOneWidget);
  await check('Bezahlt wartet auf den Code');
  final bon = (await handheldRun(t, r.sales())).single;
  await handheldRun(t, r.serverHas(bon.id));
  await handheldUntil(t, _key('hh-paid-qr'));
  await _settle(t);
  await check('Bezahlt mit Code');
  await _tap(t, 'hh-paid-print');
  await check('Bezahlt druckt');
  await _tap(t, 'hh-paid-done', next: 'hh-split', gone: 'hh-paid');
  await check('Getrennt mit dem Rest');
  await _tap(t, 'hh-split-back', next: 'handheld-order', gone: 'hh-split');
  await _tap(
    t,
    'handheld-order-back',
    next: 'handheld-tables',
    gone: 'handheld-order',
  );

  await _tap(t, 'hh-me', next: 'hh-settlement', gone: 'handheld-tables');
  await handheldUntil(t, _key('hh-settlement-receipts'));
  await _settle(t);
  await check('Abrechnung');
  await _tap(t, 'hh-settlement-print');
  await handheldUntil(t, _key('hh-settlement-printing'));
  await _settle(t);
  await check('Abrechnung gedruckt');
  r.cut();
  for (var i = 0; i < 200; i++) {
    if (cashContainer(t).read(clientStateProvider).phase != LinkPhase.online) {
      break;
    }
    await handheldTick(t);
  }
  await _settle(t);
  await check('Abrechnung ohne Verbindung');
  await endCashApp(t, r);
}

/// Jede Taste mit einem Namen: jede [Pressable], auch eine gesperrte
/// (gemessen wird ihr GestureDetector), und jede andere Fläche, die gerade
/// einen Tipp annimmt.
List<(String, Rect)> _tapTargets(WidgetTester t) {
  final out = <(String, Rect)>[];
  final tappable = find.byWidgetPredicate(
    (w) => switch (w) {
      GestureDetector g => g.onTap != null || g.onLongPress != null,
      InkResponse i => i.onTap != null || i.onLongPress != null,
      _ => false,
    },
  );
  final elements = <Element>{
    ...tappable.evaluate(),
    for (final p in find.byType(Pressable).evaluate())
      find
          .descendant(
            of: find.byElementPredicate((e) => identical(e, p)),
            matching: find.byType(GestureDetector),
          )
          .evaluate()
          .first,
  };
  for (final e in elements) {
    final box = e.renderObject! as RenderBox;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    // Die Namen: der eigene Schlüssel und jeder darüber, der nächste
    // zuerst (eine große Taste trägt innen noch `primary-…`).
    final names = <String>[
      if (e.widget.key case ValueKey<String>(:final value)) value,
    ];
    e.visitAncestorElements((a) {
      if (a.widget.key case ValueKey<String>(:final value)) names.add(value);
      return true;
    });
    out.add((names.isEmpty ? '' : names.join(' < '), rect));
  }
  return out;
}

/// Ob die Pressable mit dem Schlüssel [key] gerade einen Tipp nimmt.
bool _pressable(WidgetTester t, String key) => t
    .widgetList<Pressable>(
      find.descendant(
        of: _key(key),
        matching: find.byType(Pressable),
        matchRoot: true,
      ),
    )
    .any((p) => p.onTap != null);

/// Die Haupttaste je Bild (sie liegt ganz im Bild und unverdeckt).
String? _mainButton(String screen) => switch (screen) {
  'Bestellung mit Zahlen' => 'hh-pay',
  'Wahl' => 'hh-pay-all',
  'Getrennt ohne Auswahl' || 'Getrennt' || 'Getrennt mit dem Rest' =>
    'hh-split-next',
  'Bar mit zu wenig' || 'Bar' || 'Bar ohne Verbindung' => 'hh-cash-done',
  'Bezahlt aus der Zeile' ||
  'Bezahlt wartet auf den Code' ||
  'Bezahlt mit Code' ||
  'Bezahlt druckt' => 'hh-paid-done',
  'Abrechnung' || 'Abrechnung gedruckt' || 'Abrechnung ohne Verbindung' =>
    'hh-settlement-print',
  _ => null,
};

/// [key] liegt ganz im Telefon, und ein Tipp in seine Mitte trifft es.
void _expectWhollyVisible(WidgetTester t, String key, String where) {
  final f = _key(key).first;
  final r = t.getRect(f);
  expect(
    (Offset.zero & _phone).inflate(0.01).contains(r.topLeft) &&
        (Offset.zero & _phone).inflate(0.01).contains(r.bottomRight),
    isTrue,
    reason: '$key nicht ganz im Bild auf "$where": $r',
  );
  final hit = HitTestResult();
  t.binding.hitTestInView(hit, r.center, t.view.viewId);
  final target = t.renderObject(f);
  bool below(RenderObject o) {
    for (RenderObject? p = o; p != null; p = p.parent) {
      if (identical(p, target)) return true;
    }
    return false;
  }

  expect(
    hit.path.any((e) => e.target is RenderObject && below(e.target as RenderObject)),
    isTrue,
    reason: '$key verdeckt auf "$where"',
  );
}

/// Alles, was der Vorleser an [node] und darunter liest.
String _spoken(SemanticsNode node) {
  final parts = <String>[];
  void visit(SemanticsNode n) {
    final d = n.getSemanticsData();
    if (d.label.isNotEmpty) parts.add(d.label);
    if (d.value.isNotEmpty) parts.add(d.value);
    n.visitChildren((c) {
      visit(c);
      return true;
    });
  }

  visit(node);
  return parts.join(' ');
}

/// Jeder Vorlesetext im Baum (ohne die unsichtbaren Zeichen der
/// Leserichtung).
List<String> _allLabels(WidgetTester t) {
  final out = <String>[];
  void visit(SemanticsNode n) {
    final d = n.getSemanticsData();
    for (final s in [d.label, d.value]) {
      if (s.isNotEmpty) out.add(s.replaceAll(RegExp('[\u2066-\u2069]'), ''));
    }
    n.visitChildren((c) {
      visit(c);
      return true;
    });
  }

  for (final view in t.binding.renderViews) {
    final root = view.owner?.semanticsOwner?.rootSemanticsNode;
    if (root != null) visit(root);
  }
  return out;
}

/// Ein Betrag, wie die App ihn zeigt: "18,40 €", "20 €", "−3,15 €".
final _amount = RegExp(r'[−-]?[0-9][0-9.]*(,[0-9]{2})? €');

/// Jeder Text, der gerade zu sehen ist.
Iterable<RenderParagraph> _paragraphs(WidgetTester t) sync* {
  for (final e in find.byType(RichText).evaluate()) {
    final box = e.renderObject;
    if (box is RenderParagraph && box.attached && box.hasSize) {
      if (!box.size.isEmpty) yield box;
    }
  }
}

/// Die Zeichen [start] bis [end] von [p] stehen am Bildschirm von links
/// nach rechts (jedes sichtbare Zeichen rechts vom vorigen).
bool _leftToRight(RenderParagraph p, String text, int start, int end) {
  double? last;
  for (var i = start; i < end; i++) {
    if (text[i].trim().isEmpty || RegExp('[\u2066-\u2069]').hasMatch(text[i])) {
      continue;
    }
    final boxes = p.getBoxesForSelection(
      TextSelection(baseOffset: i, extentOffset: i + 1),
    );
    if (boxes.isEmpty) continue;
    final left = boxes.first.left;
    if (last != null && left < last - 0.5) return false;
    last = left;
  }
  return true;
}

/// So viele Beträge und Nummern prüft der Rundgang in Arabisch mindestens
/// (gezählt sind 163; die Grenze lässt Platz für kleine Änderungen am
/// Bildschirm).
const _minChecked = 100;

void main() {
  for (final lang in AppLanguage.values) {
    testWidgets(
      'jede Tippfläche auf hh-pay-choice, hh-split, hh-cash, hh-paid, '
      'hh-settlement und in den Zeilen über den Tischen ist mindestens 56 '
      'dp, auch gesperrte, in fünf Sprachen bei Schrift 1,3 (${lang.name})',
      (t) async {
        final seen = <String>[];
        await _tour(t, lang: lang, textScale: 1.3, (screen) async {
          seen.add(screen);
          expect(
            t.takeException(),
            isNull,
            reason: 'Überlauf auf "$screen" (${lang.name})',
          );
          final targets = _tapTargets(t);
          expect(targets, isNotEmpty, reason: screen);
          final small = [
            for (final (name, r) in targets)
              if (r.width < KassaTokens.handheldMinTap - 0.01 ||
                  r.height < KassaTokens.handheldMinTap - 0.01)
                '$name ${r.width.toStringAsFixed(1)} x '
                    '${r.height.toStringAsFixed(1)}',
          ];
          expect(small, isEmpty, reason: 'zu klein auf "$screen"');
          final names = {
            for (final (name, _) in targets) ...name.split(' < '),
          };
          // Gesperrte Tasten zählen mit.
          final locked = switch (screen) {
            'Getrennt ohne Auswahl' => ['hh-split-next'],
            'Bar mit zu wenig' || 'Bar ohne Verbindung' => ['hh-cash-done'],
            'Bezahlt druckt' => ['hh-paid-print'],
            'Abrechnung ohne Verbindung' => [
              'hh-settlement-reload',
              'hh-settlement-print',
            ],
            _ => const <String>[],
          };
          for (final k in locked) {
            expect(names, contains(k), reason: '$screen: $k');
            expect(_pressable(t, k), isFalse, reason: '$screen: $k gesperrt');
          }
          if (screen.startsWith('Tische')) {
            for (final k in [
              'hh-pay-line-show',
              'hh-pay-line-ok',
              if (screen == 'Tische mit Zeilen') 'hh-pay-line-more',
            ]) {
              expect(names, contains(k), reason: '$screen: $k');
            }
          }
          // Die Haupttaste ganz im Bild, das Rückgeld ganz zu lesen.
          final main = _mainButton(screen);
          if (main != null) _expectWhollyVisible(t, main, screen);
          for (final k in ['hh-cash-change', 'hh-paid-change']) {
            if (_key(k).evaluate().isNotEmpty) {
              await t.ensureVisible(_key(k));
              await t.pump();
              _expectWhollyVisible(t, k, screen);
            }
          }
          // Nichts läuft über, kein Text ist abgeschnitten, Arabisch von
          // rechts, kein deutscher Text bleibt stehen.
          await checkScreen(
            t,
            lang,
            '${lang.name} 1,3',
            screen,
            find.byType(HandheldHome),
            sameAsGerman: const {'Anna'},
          );
        });
        expect(seen, _allScreens);
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets('jede Taste hat einen Vorlesetext; Beträge werden als Betrag '
      'vorgelesen', (t) async {
    final semantics = t.ensureSemantics();
    final seen = <String>[];
    await _tour(t, (screen) async {
      seen.add(screen);
      final nameless = <String>[];
      for (final e in find.byType(Pressable).evaluate()) {
        final node = t.getSemantics(find.byWidget(e.widget).first);
        if (_spoken(node).trim().isEmpty) {
          nameless.add('${e.widget.key ?? e.widget.runtimeType}');
        }
      }
      expect(nameless, isEmpty, reason: 'ohne Namen auf "$screen"');
      // Jeder Betrag, der zu sehen ist, steht als Ganzes in einem
      // Vorlesetext; keiner liest eine Zahl mit Komma ohne "€".
      final labels = _allLabels(t);
      final shown = <String>{
        for (final p in _paragraphs(t))
          for (final m in _amount.allMatches(
            p.text.toPlainText().replaceAll(RegExp('[\u2066-\u2069]'), ''),
          ))
            m[0]!,
      };
      for (final a in shown) {
        expect(
          labels.any((l) => l.contains(a)),
          isTrue,
          reason: '"$a" auf "$screen" wird nicht als Betrag vorgelesen',
        );
      }
      final bare = [
        for (final l in labels)
          for (final m in RegExp(r'[0-9],[0-9]{2}(?! €)').allMatches(l))
            '$l (${m[0]})',
      ];
      expect(bare, isEmpty, reason: 'Zahl ohne "€" auf "$screen"');
    });
    expect(seen, _allScreens);
    semantics.dispose();
  });

  testWidgets(
    'Arabisch: Beträge und Bon-Nummern stehen von links nach rechts, der '
    'Rest von rechts nach links',
    (t) async {
      final seen = <String>[];
      // Jeder geprüfte Betrag und jede geprüfte Nummer, über alle Bilder.
      final checked = <String>[];
      await _tour(t, lang: AppLanguage.ar, (screen) async {
        seen.add(screen);
        expect(
          Directionality.of(t.element(find.byType(HandheldHome))),
          TextDirection.rtl,
          reason: screen,
        );
        // Beträge und Nummern (Bon, Tisch) am Bildschirm von links nach
        // rechts.
        final wrong = <String>[];
        for (final p in _paragraphs(t)) {
          final text = p.text.toPlainText();
          for (final m in [
            ..._amount.allMatches(text),
            ...RegExp('[0-9]{2,}').allMatches(text),
          ]) {
            checked.add(m[0]!);
            if (!_leftToRight(p, text, m.start, m.end)) {
              wrong.add('"${m[0]}" in "$text"');
            }
          }
        }
        expect(wrong, isEmpty, reason: 'von rechts auf "$screen"');
        // Der Rest von rechts nach links: "Zurück" steht rechts, und die
        // Sätze beginnen rechts.
        for (final back in [
          'hh-pay-back',
          'hh-split-back',
          'hh-cash-back',
          'hh-settlement-back',
        ]) {
          if (_key(back).evaluate().isEmpty) continue;
          expect(
            t.getCenter(_key(back)).dx,
            greaterThan(_phone.width / 2),
            reason: '$back auf "$screen"',
          );
        }
        for (final p in _paragraphs(t)) {
          final text = p.text.toPlainText();
          if (!RegExp(r'[؀-ۿ]').hasMatch(text)) continue;
          expect(
            p.textDirection,
            TextDirection.rtl,
            reason: '"$text" auf "$screen"',
          );
        }
      });
      expect(seen, _allScreens);
      // Die Prüfung ist nicht leer: viele Beträge, und die Bon-Nummer 1041
      // aus "Beleg zeigen" war dabei.
      expect(checked.length, greaterThanOrEqualTo(_minChecked));
      expect(checked, contains('1041'));
      expect(checked.where((c) => c.endsWith(' €')), isNotEmpty);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    '"weniger Bewegung": kein Übergang zwischen den Zahl-Bildschirmen',
    (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      _noMotion = true;
      _moving.clear();
      addTearDown(() => _noMotion = false);
      final seen = <String>[];
      await _tour(t, (screen) async {
        seen.add(screen);
        expect(
          MediaQuery.disableAnimationsOf(t.element(find.byType(HandheldHome))),
          isTrue,
        );
        _expectStill(t, screen);
      });
      expect(seen, _allScreens);
      expect(_moving, isEmpty);
    },
  );
}
