// Allergene im Blatt nach einem langen Tipp auf eine Artikeltaste (Stufe 3b,
// Task 10, Spec 5.3): der Block unter dem Namen. Ohne erfasste Allergene
// bleibt das Blatt wie in 1.14.0.

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/allergen.dart';
import 'package:kassa/features/login/session.dart';
import 'package:material_ui/material_ui.dart';

import '../support/demo_fixtures.dart';
import '../support/kassa_pump.dart';

Finder _key(String key) => find.byKey(Key(key));

/// Schreibt die Allergene der Artikel ([id] -> Buchstaben).
Future<void> _record(WidgetTester t, Map<String, Set<String>?> byId) async {
  final repo = containerOf(t).read(catalogRepositoryProvider);
  for (final e in byId.entries) {
    await repo.setItemAllergens(e.key, e.value);
  }
  await t.pumpAndSettle();
}

Future<void> _longPress(WidgetTester t, String id) async {
  await t.tap(_key('cat-${catalog.item(id).categoryId}'));
  await t.pump();
  await t.longPress(_key('item-$id'));
  await t.pumpAndSettle();
}

String _text(WidgetTester t, String key) {
  final texts = find.descendant(of: _key(key), matching: find.byType(Text));
  return [
    for (final w in texts.evaluate()) (w.widget as Text).data!,
  ].join('|');
}

void main() {
  testWidgets('nirgends etwas erfasst: langer Tipp zeigt das Blatt ohne '
      'sold-out-allergens', (t) async {
    await pumpKassa(t);
    await _longPress(t, 'huhn-bowl');
    expect(_key('sold-out-sheet'), findsOneWidget);
    expect(_key('sold-out-mark'), findsOneWidget);
    expect(_key('sold-out-allergens'), findsNothing);
    expect(_key('sold-out-allergens-unknown'), findsNothing);
    expect(_key('sold-out-allergens-none'), findsNothing);
    for (final l in allergenLetters) {
      expect(_key('sold-out-allergens-$l'), findsNothing);
    }
    expect(find.text('Allergene nicht erfasst'), findsNothing);
  });

  testWidgets('Huhn Bowl {A, F, N}: Block mit drei Zeilen, Buchstabe und '
      'Name', (t) async {
    await pumpKassa(t);
    await _record(t, {
      'huhn-bowl': {'N', 'A', 'F'},
    });
    await _longPress(t, 'huhn-bowl');
    expect(_key('sold-out-allergens'), findsOneWidget);
    expect(_text(t, 'sold-out-allergens-A'), 'A|Glutenhaltiges Getreide');
    expect(_text(t, 'sold-out-allergens-F'), 'F|Soja');
    expect(_text(t, 'sold-out-allergens-N'), 'N|Sesam');
    for (final l in allergenLetters.where((l) => !'AFN'.contains(l))) {
      expect(_key('sold-out-allergens-$l'), findsNothing, reason: l);
    }
    expect(_key('sold-out-allergens-none'), findsNothing);
    expect(_key('sold-out-allergens-unknown'), findsNothing);
    // Die Reihenfolge ist A, F, N und alles liegt unter dem Namen.
    final name = t.getRect(
      find.descendant(of: _key('sold-out-sheet'), matching: find.text('Huhn Bowl')),
    );
    final a = t.getRect(_key('sold-out-allergens-A'));
    final f = t.getRect(_key('sold-out-allergens-F'));
    final n = t.getRect(_key('sold-out-allergens-N'));
    expect(a.top, greaterThanOrEqualTo(name.bottom));
    expect(f.top, greaterThan(a.top));
    expect(n.top, greaterThan(f.top));
    expect(t.takeException(), isNull);
  });

  testWidgets('Cola "keine": "Keine der 14 Hauptallergene (laut '
      'Speisekarte)"', (t) async {
    await pumpKassa(t);
    await _record(t, {'cola': <String>{}});
    await _longPress(t, 'cola');
    expect(
      _text(t, 'sold-out-allergens-none'),
      'Keine der 14 Hauptallergene (laut Speisekarte)',
    );
    expect(_key('sold-out-allergens-unknown'), findsNothing);
    expect(_key('sold-out-allergens-A'), findsNothing);
  });

  testWidgets('Teigtaschen nicht erfasst, aber Huhn Bowl erfasst: "Allergene '
      'nicht erfasst"', (t) async {
    await pumpKassa(t);
    await _record(t, {
      'huhn-bowl': {'A'},
    });
    await _longPress(t, 'teigtaschen');
    expect(
      _text(t, 'sold-out-allergens-unknown'),
      'Allergene nicht erfasst',
    );
    expect(_key('sold-out-allergens-none'), findsNothing);
    expect(_key('sold-out-allergens-A'), findsNothing);
  });

  testWidgets('Sprache Türkisch: Namen türkisch, Buchstaben gleich', (t) async {
    await pumpKassa(t);
    await _record(t, {
      'huhn-bowl': {'A', 'G', 'L'},
    });
    await setSettings(t, (s) => s.copyWith(language: AppLanguage.tr));
    await _longPress(t, 'huhn-bowl');
    expect(_text(t, 'sold-out-allergens-A'), 'A|Gluten içeren tahıllar');
    expect(_text(t, 'sold-out-allergens-G'), 'G|Süt veya laktoz');
    expect(_text(t, 'sold-out-allergens-L'), 'L|Kereviz');
  });

  testWidgets('für den Chef wie für Mitarbeiter', (t) async {
    await pumpKassa(t, pin: '4711');
    expect(containerOf(t).read(sessionProvider)!.name, 'Chef');
    await _record(t, {
      'cola': {'C'},
    });
    await _longPress(t, 'cola');
    expect(_text(t, 'sold-out-allergens-C'), 'C|Ei');
    expect(_key('sold-out-mark'), findsOneWidget);
  });

  testWidgets('alle 14 Allergene auf 1024 x 600 mit Schrift 1,3: der Block '
      'rollt, sold-out-mark bleibt sichtbar und tippbar', (t) async {
    await pumpKassa(t, size: const Size(1024, 600), textScale: 1.3);
    await _record(t, {'huhn-bowl': {...allergenLetters}});
    await _longPress(t, 'huhn-bowl');
    expect(_key('sold-out-allergens'), findsOneWidget);
    final screen = t.view.physicalSize / t.view.devicePixelRatio;
    final mark = t.getRect(_key('sold-out-mark'));
    expect(mark.bottom, lessThanOrEqualTo(screen.height));
    expect(mark.top, greaterThanOrEqualTo(0));
    // Der Block rollt: nicht alle 14 Zeilen liegen im sichtbaren Teil.
    final scroll = t.getRect(_key('sold-out-allergens'));
    expect(scroll.bottom, lessThanOrEqualTo(mark.top));
    final last = _key('sold-out-allergens-R');
    expect(t.getRect(last).bottom, greaterThan(scroll.bottom));
    await t.ensureVisible(last);
    await t.pumpAndSettle();
    expect(t.getRect(last).bottom, lessThanOrEqualTo(scroll.bottom + 0.5));
    // Die Taste bleibt, wo sie war.
    expect(t.getRect(_key('sold-out-mark')), mark);
    expect(t.takeException(), isNull);
    await t.tap(_key('sold-out-mark'));
    await t.pumpAndSettle();
    expect(_key('sold-out-sheet'), findsNothing);
  });

  testWidgets('"Heute ausverkauft" geht mit dem Block wie vorher', (t) async {
    await pumpKassa(t);
    await _record(t, {
      'huhn-bowl': {'A', 'F', 'N'},
    });
    await _longPress(t, 'huhn-bowl');
    await t.tap(_key('sold-out-mark'));
    await t.pumpAndSettle();
    expect(_key('sold-out-sheet'), findsNothing);
    expect(
      find.descendant(
        of: _key('item-huhn-bowl'),
        matching: find.text('Ausverkauft'),
      ),
      findsOneWidget,
    );
    // Noch einmal lang: "Wieder da" und der Block.
    await t.longPress(_key('item-huhn-bowl'));
    await t.pumpAndSettle();
    expect(_key('sold-out-clear'), findsOneWidget);
    expect(_key('sold-out-allergens-F'), findsOneWidget);
    await t.tap(_key('sold-out-clear'));
    await t.pumpAndSettle();
    expect(_key('sold-out-sheet'), findsNothing);
  });

  /// Das Blatt zeigt auf einen Blick alle Buchstaben, ganz im sichtbaren
  /// Teil, von links nach rechts, und die Taste bleibt sichtbar.
  void expectLettersVisible(WidgetTester t, Set<String> letters) {
    final screen = t.view.physicalSize / t.view.devicePixelRatio;
    final line = _key('sold-out-allergens-letters');
    expect(line, findsOneWidget);
    final r = t.getRect(line);
    expect(r.top, greaterThanOrEqualTo(0));
    expect(r.bottom, lessThanOrEqualTo(screen.height));
    expect(r.left, greaterThanOrEqualTo(0));
    expect(r.right, lessThanOrEqualTo(screen.width));
    expect(_text(t, 'sold-out-allergens-letters'), allergenLettersText(letters));
    final mark = t.getRect(_key('sold-out-mark'));
    expect(mark.bottom, lessThanOrEqualTo(screen.height));
    expect(r.bottom, lessThanOrEqualTo(mark.top));
  }

  testWidgets('1024 x 600, Schrift 1,3, alle 14: Buchstabenzeile ganz da, '
      'Rollbalken sichtbar', (t) async {
    await pumpKassa(t, size: const Size(1024, 600), textScale: 1.3);
    await _record(t, {'huhn-bowl': {...allergenLetters}});
    await _longPress(t, 'huhn-bowl');
    expectLettersVisible(t, {...allergenLetters});
    final bar = find.descendant(
      of: _key('sold-out-sheet'),
      matching: find.byType(Scrollbar),
    );
    expect(bar, findsOneWidget);
    expect(t.widget<Scrollbar>(bar).thumbVisibility, isTrue);
    expect(t.takeException(), isNull);
  });

  testWidgets('1280 x 800, alle 14: Buchstabenzeile ganz da, Rollbalken da',
      (t) async {
    await pumpKassa(t);
    await _record(t, {'huhn-bowl': {...allergenLetters}});
    await _longPress(t, 'huhn-bowl');
    expectLettersVisible(t, {...allergenLetters});
    final scroll = t.getRect(_key('sold-out-allergens'));
    var visible = 0;
    for (final l in allergenLetters) {
      final r = t.getRect(_key('sold-out-allergens-$l'));
      if (r.top >= scroll.top - 0.5 && r.bottom <= scroll.bottom + 0.5) {
        visible++;
      }
    }
    // ignore: avoid_print
    print('1280 x 800: $visible von 14 Zeilen ohne Rollen sichtbar');
    final bar = find.descendant(
      of: _key('sold-out-sheet'),
      matching: find.byType(Scrollbar),
    );
    expect(bar, findsOneWidget);
    expect(t.widget<Scrollbar>(bar).thumbVisibility, isTrue);
    expect(visible, greaterThanOrEqualTo(5));
  });

  testWidgets('drei Allergene: alle Zeilen sichtbar, Buchstabenzeile "A, F, N"',
      (t) async {
    await pumpKassa(t);
    await _record(t, {
      'huhn-bowl': {'A', 'F', 'N'},
    });
    await _longPress(t, 'huhn-bowl');
    expectLettersVisible(t, {'A', 'F', 'N'});
    final scroll = t.getRect(_key('sold-out-allergens'));
    for (final l in ['A', 'F', 'N']) {
      final r = t.getRect(_key('sold-out-allergens-$l'));
      expect(r.top, greaterThanOrEqualTo(scroll.top - 0.5), reason: l);
      expect(r.bottom, lessThanOrEqualTo(scroll.bottom + 0.5), reason: l);
    }
  });
}
