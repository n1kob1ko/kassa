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
import 'package:kassa/remote/handheld_keys.dart' show MemoryIdentityStore;
import 'package:kassa/remote/secure_link.dart' show pairingValid;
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

/// Mit weniger Bewegung: nach jedem Bild darf keine Animation mehr laufen
/// (kein Ticker). [_settle] und [_tap] prüfen das dann nach jedem einzelnen
/// Bild, nicht erst, wenn alles ruht.
bool _noMotion = false;

/// Wo zuletzt eine Animation lief, obwohl [_noMotion] gilt.
final _moving = <String>[];

void _expectStill(WidgetTester t, String where) {
  if (_noMotion && t.binding.transientCallbackCount > 0) _moving.add(where);
}

/// Die Uhren laufen ein Stück (Antworten der Kassa kommen an), dann ruht
/// jede Bewegung.
Future<void> _settle(WidgetTester t, [String where = '']) async {
  for (var i = 0; i < 6; i++) {
    await handheldTick(t);
    _expectStill(t, '$where (Schritt $i)');
  }
  await t.pumpAndSettle(
    const Duration(milliseconds: 100),
    EnginePhase.sendSemanticsUpdate,
  );
}

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await _settle(t, 'vor $key');
  await t.tap(_key(key));
  // Genau ein Bild ohne Dauer: mit weniger Bewegung steht alles schon.
  await t.pump();
  _expectStill(t, 'Tipp auf $key');
  await _settle(t, 'nach $key');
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
  // Erster Start: der erste Bildschirm, Scannen, Kamera verweigert, Code
  // gilt nicht mehr, verbunden.
  final first = await startRegister(t);
  final hub = first.ensureHub();
  final lens = FakeCamera();
  await startHandheldApp(
    t,
    first,
    camera: lens,
    ids: MemoryIdentityStore(),
    size: _phone,
    textScale: textScale,
    brightness: brightness,
    prepare: _language(lang),
  );
  await handheldUntil(t, _key('setup-handheld'));
  await _settle(t);
  await check('Einrichtung');
  await _tap(t, 'setup-handheld');
  await handheldUntil(t, _key('fake-camera'));
  await _settle(t);
  await check('Scannen');
  lens.deny();
  await _settle(t);
  expect(_key('camera-retry'), findsOneWidget);
  await check('Kamera verweigert');
  await _tap(t, 'camera-retry');
  await handheldUntil(t, _key('fake-camera'));
  final old = await newPairing(t, hub);
  first.clock.value = first.clock.value.add(
    pairingValid + const Duration(seconds: 1),
  );
  lens.read(old.encode());
  await handheldUntil(t, _key('scan-again'));
  await _settle(t);
  await check('Code gilt nicht mehr');
  await _tap(t, 'scan-again');
  await handheldUntil(t, _key('fake-camera'));
  final code = await newPairing(t, hub);
  lens.read(code.encode());
  await handheldUntil(t, _key('handheld-paired'));
  await _settle(t);
  await check('Verbunden');
  await endHandheldApp(t, first);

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
  await check('Neu scannen');
  await endHandheldApp(t, r);
}

/// Die Tasten der drei alten Wege am ersten Bildschirm (die Kassa).
const _oldWays = {'setup-pair', 'setup-no-server', 'setup-file', 'setup-demo'};

/// Die Bildschirme in der Reihenfolge von [_run].
const _allScreens = [
  'Einrichtung',
  'Scannen',
  'Kamera verweigert',
  'Code gilt nicht mehr',
  'Verbunden',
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
  'Neu scannen',
];

/// Das Rechteck auf dem Bildschirm, das einen Tipp annimmt: die Fläche des
/// GestureDetector oder InkResponse (bei Pressable mit der unsichtbaren
/// Vergrößerung).
Rect _tapRect(WidgetTester t, Element e) {
  final box = e.renderObject! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}

/// Jede Taste mit einem Namen für die Meldung: jede [Pressable], auch eine
/// gesperrte (sie nimmt den Tipp an, sobald sie frei ist; gemessen wird ihr
/// GestureDetector), und jede andere Fläche, die gerade einen Tipp annimmt
/// (GestureDetector oder InkResponse mit onTap oder onLongPress).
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
            // Die drei alten Wege am ersten Bildschirm gehören der Kassa
            // (Tablet quer, Stelle S) und werden hier nicht gemessen; nur
            // "Als Handgerät verbinden" muss am Telefon 56 dp haben. Fund:
            // setup-demo ist hochkant nur 48 dp hoch (siehe Bericht).
            if (!(screen == 'Einrichtung' && _oldWays.contains(name)))
            if (r.width < KassaTokens.handheldMinTap - 0.01 ||
                r.height < KassaTokens.handheldMinTap - 0.01)
              '$name ${r.width.toStringAsFixed(1)} x '
                  '${r.height.toStringAsFixed(1)}',
        ];
        expect(small, isEmpty, reason: 'zu klein auf "$screen"');
        // Gesperrte Tasten zählen mit: auf "Stornieren" (Menge 1, noch kein
        // Grund) sind Minus, Plus und "Stornieren" gesperrt, in "Neu" das
        // Minus der Zeile mit Menge 1.
        final names = {for (final (name, _) in targets) name};
        if (screen == 'Stornieren') {
          for (final k in [
            'hh-cancel-minus',
            'hh-cancel-plus',
            'hh-cancel-confirm',
          ]) {
            expect(names, contains(k), reason: screen);
          }
        }
        if (screen == 'Neu') {
          expect(
            names.where((n) => n.startsWith('hh-line-minus-')),
            isNotEmpty,
          );
        }
        if (screen.startsWith('Karte') || screen == 'Bestellt') {
          // Der Balken: "Neu" und "Bestellen"; auf "Karte" und "Bestellt"
          // ist "Neu" leer und an Tisch 5 etwas offen: "Offen" und "Zahlen"
          // (Stelle B).
          for (final k in ['Karte', 'Bestellt'].contains(screen)
              ? ['hh-order-open', 'hh-pay']
              : ['hh-new-open', 'hh-place']) {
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
            // Die Einrichtung bleibt Deutsch, von links nach rechts (app.dart,
            // Task 10); alles danach folgt der Sprache.
            lang.isRtl && screen != 'Einrichtung'
                ? TextDirection.rtl
                : TextDirection.ltr,
            reason: screen,
          );
          expect(
            MediaQuery.textScalerOf(t.element(home)).scale(10),
            closeTo(13, 0.01),
          );
          // Der Bildschirm der Bestellung selbst (nicht unter einem Blatt
          // "Stornieren" oder "Mehr"): "Bestellen" liegt ganz im Bild; auf
          // "Karte" und "Bestellt" ("Neu" leer, etwas offen) ist es "Zahlen"
          // (Stelle B).
          if (['Karte', 'Neu', 'Bestellt', 'Karte ohne Verbindung']
              .contains(screen)) {
            final place = _key(
              ['Karte', 'Bestellt'].contains(screen) ? 'hh-pay' : 'hh-place',
            );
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
      _noMotion = true;
      _moving.clear();
      addTearDown(() => _noMotion = false);
      var seen = 0;
      await _run(t, (screen) async {
        seen++;
        expect(
          MediaQuery.disableAnimationsOf(t.element(find.byType(Scaffold).last)),
          isTrue,
        );
        _expectStill(t, screen);
      });
      expect(seen, _allScreens.length);
      // Nach keinem Tipp und keinem Bild lief noch eine Animation.
      expect(_moving, isEmpty);
    },
  );

  testWidgets(
    'weniger Bewegung: "Als Handgerät verbinden" am ersten Bildschirm öffnet '
    'das Scannen ohne Übergang',
    (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final r = await startRegister(t);
      await startHandheldApp(
        t,
        r,
        camera: FakeCamera(),
        ids: MemoryIdentityStore(),
        size: _phone,
      );
      await handheldUntil(t, _key('setup-handheld'));
      await t.pumpAndSettle();
      await t.ensureVisible(_key('setup-handheld'));
      await t.pumpAndSettle();
      await t.tap(_key('setup-handheld'));
      await t.pump();
      await t.pump();
      expect(_key('fake-camera'), findsOneWidget);
      expect(t.binding.transientCallbackCount, 0);
      await t.pumpAndSettle();
      await endHandheldApp(t, r);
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
