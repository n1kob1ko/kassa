// Das Handgerät im Ganzen auf einem kleinen Telefon (Stufe 4b-1, Task 16,
// Spec 6 Punkt 6, 7): jeder Bildschirm (PIN, Sprache, Tische, Karte,
// Extras, Neu, Bestellt, Stornieren, Mehr, Tisch wechseln, ohne
// Verbindung) wird der Reihe nach geöffnet, gegen eine echte Kassa mit
// Zentrale (Leitungen im Speicher). An jedem Bildschirm prüft ein Test
// etwas anderes: Tippflächen, Textfelder, Überlauf in fünf Sprachen bei
// 360 x 640 und Schrift 1,3, Vorlesetexte, weniger Bewegung.

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/devices/printer.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/remote/client.dart' show LinkPhase;
import 'package:kassa/remote/remote_providers.dart';
import 'package:kassa/ui/pressable.dart';
import 'package:kassa/ui/tokens.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/demo_fixtures.dart' as demo;
import '../../support/remote_harness.dart';

const _phone = Size(360, 640);

Finder _key(String k) => find.byKey(Key(k));

final _pommes = demo.catalog.item('pommes');

/// Tisch 5 gehört dem Chef: Runde 1 (Gang 1) mit zwei Cola und
/// Teigtaschen, Runde 2 (Gang 2) mit zwei Pommes. Tisch 2 gehört Anna, sein
/// Küchenbon fehlt.
Future<void> _twoRounds(WidgetTester t, RegisterUnderTest r) async {
  await handheldRun(
    t,
    r.placeAtRegister(
      orderId: 'tisch-5',
      kind: OrderKind.table,
      number: 5,
      roundId: 'runde-1',
      lines: const Cart.empty()
          .add(demo.cola)
          .add(demo.cola)
          .add(demo.teigtaschen),
      staff: r.chef,
    ),
  );
  await handheldRun(
    t,
    r.placeAtRegister(
      orderId: 'tisch-5',
      kind: OrderKind.table,
      number: 5,
      roundId: 'runde-2',
      lines: const Cart.empty().nextCourse(1).add(_pommes).add(_pommes),
      staff: r.chef,
    ),
  );
  // Tisch 2: der Küchenbon scheitert (die Zeile mit "Drucken" über den
  // Tischen).
  r.printer.next = const PrintOutcome.failed(PrintProblem.timeout);
  await handheldRun(
    t,
    r.placeAtRegister(
      orderId: 'tisch-2',
      kind: OrderKind.table,
      number: 2,
      roundId: 'runde-3',
      lines: const Cart.empty().add(demo.teigtaschen),
      staff: r.anna,
    ),
  );
  await handheldRun(t, r.untilPrinted());
}

Future<void> Function(ProviderContainer c) _language(AppLanguage lang) =>
    (c) async {
      final settings = c.read(settingsRepositoryProvider);
      await settings.save((await settings.current()).copyWith(language: lang));
    };

/// Wie lange ein Bildschirm höchstens in Bewegung sein darf (mit weniger
/// Bewegung kürzer).
Duration _settleLimit = const Duration(minutes: 10);

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await handheldTick(t);
  }
  await t.pumpAndSettle(
    const Duration(milliseconds: 100),
    EnginePhase.sendSemanticsUpdate,
    _settleLimit,
  );
}

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await _settle(t);
  await t.tap(_key(key));
  await _settle(t);
}

LinkPhase _phase(WidgetTester t) =>
    handheldContainer(t).read(clientStateProvider).phase;

/// Ein Bildschirm des Handgeräts ist offen; [screen] nennt ihn.
typedef _Check = Future<void> Function(String screen);

/// Öffnet jeden Bildschirm des Handgeräts der Reihe nach und ruft an jedem
/// [check]. Am Anfang steht die PIN-Eingabe (Kassa mit [_twoRounds]); der
/// Chef meldet sich an (nur er darf stornieren).
Future<void> _tour(
  WidgetTester t,
  RegisterUnderTest r,
  _Check check,
) async {
  await check('PIN');
  await _tap(t, 'login-language');
  await check('Sprache');
  // Das Blatt der Sprachen schließt ohne Wahl.
  await t.tapAt(const Offset(180, 20));
  await _settle(t);
  expect(_key('handheld-pin'), findsOneWidget);

  await enterHandheldPin(t, chefPin);
  await handheldUntil(t, _key('handheld-tables'));
  await _settle(t);
  expect(_key('hh-slip-print'), findsOneWidget);
  await check('Tische');

  await _tap(t, 'hh-table-5');
  expect(_key('handheld-order'), findsOneWidget);
  await check('Karte');

  await _tap(t, 'hh-cat-bowls');
  await _tap(t, 'hh-item-huhn-bowl');
  expect(_key('hh-modifier'), findsOneWidget);
  await check('Extras');
  await _tap(t, 'hh-modifier-back');

  await _tap(t, 'hh-tab-ordered');
  expect(_key('hh-ordered'), findsOneWidget);
  await check('Bestellt');

  final order = (await handheldRun<Order?>(t, r.orders.find('tisch-5')))!;
  final teig = order.lines.firstWhere(
    (l) => l.snapshot.itemId == 'teigtaschen',
  );
  await _tap(t, 'ordered-line-${teig.id}');
  expect(_key('hh-cancel-sheet'), findsOneWidget);
  await check('Stornieren');
  await _tap(t, 'hh-cancel-close');

  await _tap(t, 'hh-more');
  expect(_key('hh-more-sheet'), findsOneWidget);
  await check('Mehr');
  await _tap(t, 'hh-more-move');
  expect(_key('hh-move-7'), findsOneWidget);
  await check('Tisch wechseln');
  await _tap(t, 'hh-more-back');
  await _tap(t, 'hh-more-hand-over');
  expect(_key('hand-over-to-${r.anna.id}'), findsOneWidget);
  await check('Übergeben');
  await _tap(t, 'hh-more-back');
  await _tap(t, 'hh-more-close');
  expect(_key('hh-more-sheet'), findsNothing);

  // "Neu" mit einem Artikel (danach ist "Tisch wechseln" gesperrt).
  await _tap(t, 'hh-tab-menu');
  await _tap(t, 'hh-cat-snacks');
  await _tap(t, 'hh-item-teigtaschen');
  await _tap(t, 'hh-new-open');
  expect(_key('hh-new-sheet'), findsOneWidget);
  await check('Neu');
  final line = handheldContainer(t)
      .read(handheldDraftsProvider)
      .drafts
      .value['table:5']!
      .cart
      .lines
      .single;
  await _tap(t, 'hh-line-remove-${line.lineId}');
  expect(_key('undo'), findsOneWidget);
  await check('Neu mit Rückgängig');
  await _tap(t, 'undo');
  await _tap(t, 'hh-new-close');

  // Ohne Verbindung: der rote Balken über der Bestellung und den Tischen.
  r.reachable = false;
  final (hand, reg) = r.links.last;
  reg.onSend = (_) => null;
  hand.cut();
  for (var i = 0; i < 200 && _key('hh-offline-bar').evaluate().isEmpty; i++) {
    await handheldTick(t);
  }
  expect(_phase(t), isNot(LinkPhase.online));
  await t.pumpAndSettle();
  expect(_key('hh-offline-bar'), findsOneWidget);
  await check('Karte ohne Verbindung');
  await _tap(t, 'handheld-order-back');
  expect(_key('handheld-tables'), findsOneWidget);
  await check('Tische ohne Verbindung');
}

/// Startet Kassa und Handgerät (360 x 640) und geht durch alle
/// Bildschirme.
Future<void> _run(
  WidgetTester t,
  _Check check, {
  AppLanguage lang = AppLanguage.de,
  double textScale = 1.0,
  Brightness brightness = Brightness.light,
}) async {
  final register = await startRegister(t);
  await _twoRounds(t, register);
  await startPairedHandheld(
    t,
    register,
    size: _phone,
    textScale: textScale,
    brightness: brightness,
    prepare: _language(lang),
  );
  await _tour(t, register, check);
  await endHandheldApp(t, register);

  // Die Bildschirme, auf denen das Handgerät nicht arbeiten kann; je mit
  // einer neuen Kassa.
  Future<void> start(
    RegisterUnderTest r, {
    String Function()? version,
    FakeCamera? camera,
  }) async {
    final paired = await pairedIdentity(t, r);
    await startHandheldApp(
      t,
      r,
      camera: camera ?? FakeCamera(),
      ids: paired.ids,
      size: _phone,
      textScale: textScale,
      brightness: brightness,
      version: version,
      prepare: (c) async {
        await c
            .read(settingsRepositoryProvider)
            .becomeHandheld(
              registerName: 'YICHI',
              registerAddress: harnessAddress,
              number: paired.number,
            );
        await _language(lang)(c);
      },
    );
  }

  // Ohne Kassa: erst "Verbinde …", nach zehn Sekunden "Kassa nicht
  // gefunden".
  var r = await startRegister(t);
  r.reachable = false;
  await start(r);
  await handheldUntil(t, _key('handheld-connecting'));
  await _settle(t);
  await check('Verbinde');
  await handheldUntil(t, _key('hh-not-found'), steps: 260);
  await _settle(t);
  await check('Kassa nicht gefunden');
  await endHandheldApp(t, r);

  // Eine andere Version.
  r = await startRegister(t);
  await start(r, version: () => '1.16.0');
  await handheldUntil(t, _key('hh-version'));
  await _settle(t);
  await check('Version');
  await endHandheldApp(t, r);

  // An der Kassa entfernt; "Neu scannen" öffnet die Kamera.
  r = await startRegister(t);
  final camera = FakeCamera();
  await start(r, camera: camera);
  await handheldUntil(t, _key('handheld-pin'));
  for (var i = 0; i < 200 && _phase(t) != LinkPhase.online; i++) {
    await handheldTick(t);
  }
  final id = await handheldRun(
    t,
    handheldContainer(t).read(identityStoreProvider).read(),
  );
  await handheldRun(t, r.hub.remove(id!.deviceId));
  await handheldUntil(t, _key('hh-removed'));
  await _settle(t);
  await check('Entfernt');
  await _tap(t, 'hh-rescan');
  await handheldUntil(t, _key('fake-camera'));
  await _settle(t);
  await check('Scannen');
  await endHandheldApp(t, r);
}

/// Die Bildschirme in der Reihenfolge von [_run].
const _allScreens = [
  'PIN',
  'Sprache',
  'Tische',
  'Karte',
  'Extras',
  'Bestellt',
  'Stornieren',
  'Mehr',
  'Tisch wechseln',
  'Übergeben',
  'Neu',
  'Neu mit Rückgängig',
  'Karte ohne Verbindung',
  'Tische ohne Verbindung',
  'Verbinde',
  'Kassa nicht gefunden',
  'Version',
  'Entfernt',
  'Scannen',
];

/// Das Rechteck auf dem Bildschirm, das einen Tipp annimmt: die Fläche des
/// GestureDetector oder InkResponse (bei Pressable mit der unsichtbaren
/// Vergrößerung).
Rect _tapRect(WidgetTester t, Element e) {
  final box = e.renderObject! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}

/// Jede Fläche, die gerade einen Tipp annimmt (onTap oder onLongPress),
/// mit einem Namen für die Meldung.
List<(String, Rect)> _tapTargets(WidgetTester t) {
  final out = <(String, Rect)>[];
  final tappable = find.byWidgetPredicate(
    (w) => switch (w) {
      GestureDetector g => g.onTap != null || g.onLongPress != null,
      InkResponse i => i.onTap != null || i.onLongPress != null,
      _ => false,
    },
  );
  for (final e in tappable.evaluate()) {
    final rect = _tapRect(t, e);
    // Der Name: der eigene Schlüssel oder der nächste darüber.
    String name = '';
    e.visitAncestorElements((a) {
      final k = a.widget.key;
      if (k is ValueKey<String>) {
        name = k.value;
        return false;
      }
      return true;
    });
    final own = e.widget.key;
    out.add((own is ValueKey<String> ? own.value : name, rect));
  }
  return out;
}

void main() {
  testWidgets(
    'jede Tippfläche jedes Bildschirms des Handgeräts ist mindestens 56 dp '
    'hoch und breit (Tische, Karte, Extras, Neu, Bestellt, Stornieren, Mehr, '
    'PIN, Balken)',
    (t) async {
      final screens = <String>[];
      await _run(t, (screen) async {
        screens.add(screen);
        final targets = _tapTargets(t);
        // "Verbinde …" hat keine Taste; jeder andere Bildschirm hat welche.
        if (screen != 'Verbinde') {
          expect(targets, isNotEmpty, reason: screen);
        }
        final small = [
          for (final (name, r) in targets)
            if (r.width < KassaTokens.handheldMinTap - 0.01 ||
                r.height < KassaTokens.handheldMinTap - 0.01)
              '$name ${r.width.toStringAsFixed(1)} x '
                  '${r.height.toStringAsFixed(1)}',
        ];
        expect(small, isEmpty, reason: 'zu klein auf "$screen"');
        if (screen.startsWith('Karte') || screen == 'Bestellt') {
          // Der Balken: "Neu" und "Bestellen".
          for (final k in ['hh-new-open', 'hh-place']) {
            final r = t.getRect(_key(k));
            expect(r.height, greaterThanOrEqualTo(56), reason: '$screen $k');
            expect(r.width, greaterThanOrEqualTo(56), reason: '$screen $k');
          }
        }
      });
      expect(screens, _allScreens);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('kein Bildschirm des Handgeräts hat ein Textfeld', (t) async {
    var seen = 0;
    await _run(t, (screen) async {
      seen++;
      expect(find.byType(EditableText), findsNothing, reason: screen);
      expect(find.byType(TextField), findsNothing, reason: screen);
    });
    expect(seen, _allScreens.length);
  });

  for (final lang in AppLanguage.values) {
    testWidgets(
      'jeder Bildschirm des Handgeräts in jeder der fünf Sprachen bei 360 x '
      '640 und Schrift 1,3: kein Überlauf; arabisch von rechts nach links; '
      'hh-place ganz sichtbar (${lang.name})',
      (t) async {
        var seen = 0;
        await _run(t, textScale: 1.3, lang: lang, (screen) async {
          seen++;
          expect(
            t.takeException(),
            isNull,
            reason: 'Überlauf auf "$screen" (${lang.name})',
          );
          final home = find.byType(Scaffold).last;
          expect(
            Directionality.of(t.element(home)),
            lang.isRtl ? TextDirection.rtl : TextDirection.ltr,
            reason: screen,
          );
          expect(
            MediaQuery.textScalerOf(t.element(home)).scale(10),
            closeTo(13, 0.01),
          );
          // Der Bildschirm der Bestellung selbst (nicht unter einem Blatt
          // "Stornieren" oder "Mehr"): "Bestellen" liegt ganz im Bild.
          if (['Karte', 'Neu', 'Bestellt', 'Karte ohne Verbindung']
              .contains(screen)) {
            final place = _key('hh-place');
            expect(place, findsOneWidget, reason: screen);
            final r = t.getRect(place);
            expect(
              const Offset(0, 0) & _phone,
              predicate<Rect>(
                (s) => s.contains(r.topLeft) &&
                    s.contains(r.bottomRight - const Offset(0.01, 0.01)),
              ),
              reason: '"Bestellen" ganz im Bild auf "$screen": $r',
            );
            // Nichts liegt darüber: ein Tipp in die Mitte trifft die Taste.
            final hit = HitTestResult();
            t.binding.hitTestInView(hit, r.center, t.view.viewId);
            final placeBox = t.renderObject(place);
            expect(
              hit.path.any((p) => identical(p.target, placeBox)) ||
                  hit.path.any(
                    (p) =>
                        p.target is RenderObject &&
                        _isBelow(p.target as RenderObject, placeBox),
                  ),
              isTrue,
              reason: '"Bestellen" verdeckt auf "$screen"',
            );
          }
        });
        expect(seen, _allScreens.length);
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Vorlesetexte: jede Kachel, jede Taste ohne Text und der Punkt der '
    'Verbindung haben einen Namen',
    (t) async {
      final semantics = t.ensureSemantics();
      var seen = 0;
      await _run(t, (screen) async {
        seen++;
        final nameless = <String>[];
        for (final e in find.byType(Pressable).evaluate()) {
          final node = t.getSemantics(find.byWidget(e.widget).first);
          // Der Name einer Taste: ihr eigener Vorlesetext oder der Text in
          // ihr (so liest ihn auch der Vorleser).
          if (_spoken(node).trim().isEmpty) {
            nameless.add('${e.widget.key ?? e.widget.runtimeType}');
          }
        }
        expect(nameless, isEmpty, reason: 'ohne Namen auf "$screen"');
        // Die Kacheln der Tische tragen Nummer und Zustand.
        if (screen.startsWith('Tische')) {
          final tile = t.getSemantics(_key('hh-table-5')).getSemanticsData();
          expect(tile.label, contains('5'), reason: screen);
          expect(tile.label, contains('Chef'), reason: screen);
        }
        // Der Punkt der Verbindung: oben an der PIN-Eingabe.
        if (screen == 'PIN') {
          final link = t
              .getSemantics(
                find.ancestor(
                  of: _key('link-status'),
                  matching: find.byType(Semantics),
                ).first,
              )
              .getSemanticsData();
          expect(link.label, contains('YICHI'));
        }
      });
      expect(seen, _allScreens.length);
      semantics.dispose();
    },
  );

  testWidgets(
    'weniger Bewegung (disableAnimations): kein Bildschirm des Handgeräts '
    'bleibt in einer Animation hängen',
    (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      // Jeder Übergang ist nach einer Sekunde vorbei (sonst scheitert
      // pumpAndSettle).
      _settleLimit = const Duration(seconds: 1);
      addTearDown(() => _settleLimit = const Duration(minutes: 10));
      var seen = 0;
      await _run(t, (screen) async {
        seen++;
        expect(
          MediaQuery.disableAnimationsOf(t.element(find.byType(Scaffold).last)),
          isTrue,
        );
        // Keine Animation läuft mehr.
        expect(t.binding.transientCallbackCount, 0, reason: screen);
      });
      expect(seen, _allScreens.length);
    },
  );
}

bool _isBelow(RenderObject child, RenderObject ancestor) {
  RenderObject? o = child;
  while (o != null) {
    if (identical(o, ancestor)) return true;
    o = o.parent;
  }
  return false;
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
