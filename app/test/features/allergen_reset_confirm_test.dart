import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/catalog_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/sync_state_repository.dart';
import 'package:kassa/ui/app_toggle.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_server.dart';
import '../support/items_pump.dart';
import '../support/kassa_pump.dart';
import '../support/pump.dart';

// "Wieder auf nicht erfasst" fragt erst nach (Schlussprüfung Stufe 3b, I1):
// ein Tipp schreibt nichts, erst "Löschen" schreibt.

/// Speicher, dessen Schreiben der Allergene scheitert.
class _FailingCatalog extends CatalogRepository {
  _FailingCatalog(super.db);

  @override
  Future<void> setItemAllergens(String itemId, Set<String>? allergens) =>
      Future.error(StateError('Platte voll'));
}

/// Speicher, der die Aufrufe von `setItemAllergens` zählt.
class _CountingCatalog extends CatalogRepository {
  _CountingCatalog(super.db);

  final calls = <Set<String>?>[];

  @override
  Future<void> setItemAllergens(String itemId, Set<String>? allergens) {
    calls.add(allergens);
    return super.setItemAllergens(itemId, allergens);
  }
}

Finder _key(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester t, String key) async {
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

bool _on(WidgetTester t, String letter) => t
    .widget<AppToggle>(
      find.descendant(
        of: _key('allergen-toggle-$letter'),
        matching: find.byType(AppToggle),
      ),
    )
    .value;

Future<Set<String>?> _stored(WidgetTester t) async =>
    (await catalogNow(t)).item('cola').allergens;

Future<int> _pendingChanges(WidgetTester t) async => [
  for (final e in await containerOf(t).read(outboxRepositoryProvider).nextBatch())
    if (e.kind == 'item_change') e,
].length;

Future<void> _pair(WidgetTester t) => SyncStateRepository(
  containerOf(t).read(databaseProvider),
).saveRegister(
  registerId: FakeServer.registerId,
  registerName: 'Kassa 1',
  businessId: FakeServer.businessId,
);

/// Die Cola hat {A, G} erfasst, das Blatt ist offen.
Future<void> _open(
  WidgetTester t, {
  List<Override>? overrides,
  Size size = const Size(1280, 800),
  double textScale = 1.0,
}) async {
  await pumpItems(t, overrides: overrides, size: size, textScale: textScale);
  // Mit dem echten Speicher, auch wenn der Test einen scheiternden einsetzt.
  await CatalogRepository(
    containerOf(t).read(databaseProvider),
  ).setItemAllergens('cola', {'A', 'G'});
  await t.pumpAndSettle();
  await openItem(t, 'cola');
  await t.ensureVisible(_key('detail-allergens'));
  await t.pumpAndSettle();
  await _tap(t, 'detail-allergens');
}

void main() {
  testWidgets('Tipp auf "Wieder auf nicht erfasst" schreibt nichts und zeigt '
      'die Frage mit "Zurück" und "Löschen"', (t) async {
    late _CountingCatalog counting;
    await _open(
      t,
      overrides: [
        ...await memoryOverrides(),
        catalogRepositoryProvider.overrideWith(
          (ref) => counting = _CountingCatalog(ref.watch(databaseProvider)),
        ),
      ],
    );
    counting.calls.clear();
    expect(_key('allergen-reset-question'), findsNothing);
    await _tap(t, 'allergen-reset');
    expect(counting.calls, isEmpty);
    expect(_key('allergen-sheet'), findsOneWidget);
    expect(
      find.text(
        'Die erfassten Allergene löschen? Der Artikel steht dann wieder auf '
        '„Nicht erfasst“.',
      ),
      findsOneWidget,
    );
    expect(_key('allergen-reset-question'), findsOneWidget);
    expect(_key('allergen-reset-back'), findsOneWidget);
    expect(_key('allergen-reset-confirm'), findsOneWidget);
    expect(
      find.descendant(
        of: _key('allergen-reset-back'),
        matching: find.text('Zurück'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _key('allergen-reset-confirm'),
        matching: find.text('Löschen'),
      ),
      findsOneWidget,
    );
    // "Zurück" am Anfang, "Löschen" am Ende; beide mindestens 56 dp hoch.
    final back = t.getRect(_key('allergen-reset-back'));
    final confirm = t.getRect(_key('allergen-reset-confirm'));
    expect(back.left, lessThan(confirm.left));
    expect(back.height, greaterThanOrEqualTo(56));
    expect(confirm.height, greaterThanOrEqualTo(56));
    // Die zwei Tasten sind weg.
    expect(_key('allergen-save'), findsNothing);
    expect(_key('allergen-reset'), findsNothing);
    expect(await _stored(t), {'A', 'G'});
    expect(t.takeException(), isNull);
  });

  testWidgets('"Zurück": die zwei Tasten sind wieder da, der Artikel hat weiter '
      '{A, G}, die Schalter stehen wie vorher', (t) async {
    await _open(t);
    await _tap(t, 'allergen-toggle-C');
    expect(_on(t, 'C'), isTrue);
    await _tap(t, 'allergen-reset');
    await _tap(t, 'allergen-reset-back');
    expect(_key('allergen-reset-question'), findsNothing);
    expect(_key('allergen-save'), findsOneWidget);
    expect(_key('allergen-reset'), findsOneWidget);
    expect(_key('allergen-sheet'), findsOneWidget);
    expect(_on(t, 'A'), isTrue);
    expect(_on(t, 'C'), isTrue);
    expect(_on(t, 'G'), isTrue);
    expect(_on(t, 'B'), isFalse);
    expect(await _stored(t), {'A', 'G'});
  });

  testWidgets('"Löschen": der Artikel hat null, das Blatt ist zu; gekoppelt '
      'entsteht genau ein Eintrag mit value null', (t) async {
    await pumpItems(t);
    await containerOf(
      t,
    ).read(catalogRepositoryProvider).setItemAllergens('cola', {'A', 'G'});
    await _pair(t);
    final before = await _pendingChanges(t);
    expect(before, 0);
    await openItem(t, 'cola');
    await t.ensureVisible(_key('detail-allergens'));
    await t.pumpAndSettle();
    await _tap(t, 'detail-allergens');
    await _tap(t, 'allergen-reset');
    expect(await _pendingChanges(t), before);
    await _tap(t, 'allergen-reset-confirm');
    expect(_key('allergen-sheet'), findsNothing);
    expect(await _stored(t), isNull);
    expect(
      t.widget<Text>(_key('detail-allergens-value')).data,
      'Nicht erfasst',
    );
    final entries = [
      for (final e
          in await containerOf(t).read(outboxRepositoryProvider).nextBatch())
        if (e.kind == 'item_change') e,
    ];
    expect(entries, hasLength(1));
    expect(entries.last.ref, 'cola');
    expect(entries.last.field, 'allergens');
    // Der Wert steht als JSON: null (nicht erfasst), nicht "" (keine).
    expect(entries.last.value, 'null');
  });

  testWidgets('während der Frage schalten die Schalter nicht', (t) async {
    await _open(t);
    await _tap(t, 'allergen-reset');
    await t.ensureVisible(_key('allergen-toggle-C'));
    await t.pumpAndSettle();
    await t.tap(_key('allergen-toggle-C'), warnIfMissed: false);
    await t.pumpAndSettle();
    expect(_on(t, 'C'), isFalse);
    await t.tap(_key('allergen-toggle-A'), warnIfMissed: false);
    await t.pumpAndSettle();
    expect(_on(t, 'A'), isTrue);
    expect(_key('allergen-reset-question'), findsOneWidget);
  });

  testWidgets('Zurück-Pfeil während der Frage schließt ohne Schreiben', (
    t,
  ) async {
    await _open(t);
    await _tap(t, 'allergen-reset');
    await _tap(t, 'allergen-back');
    expect(_key('allergen-sheet'), findsNothing);
    expect(await _stored(t), {'A', 'G'});
    // Auch das Zurück des Systems.
    await _tap(t, 'detail-allergens');
    await _tap(t, 'allergen-reset');
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(_key('allergen-sheet'), findsNothing);
    expect(await _stored(t), {'A', 'G'});
  });

  testWidgets('"Löschen" scheitert: der Hinweis steht da, der Artikel hat '
      'weiter {A, G}', (t) async {
    await _open(
      t,
      overrides: [
        ...await memoryOverrides(),
        catalogRepositoryProvider.overrideWith(
          (ref) => _FailingCatalog(ref.watch(databaseProvider)),
        ),
      ],
    );
    await _tap(t, 'allergen-reset');
    await _tap(t, 'allergen-reset-confirm');
    expect(_key('allergen-sheet'), findsOneWidget);
    expect(
      find.descendant(
        of: _key('allergen-sheet'),
        matching: find.text('Das hat nicht geklappt. Bitte nochmal versuchen.'),
      ),
      findsOneWidget,
    );
    expect(_key('allergen-reset-question'), findsOneWidget);
    // Nach dem Scheitern lässt sich zurückgehen.
    await _tap(t, 'allergen-reset-back');
    expect(_key('allergen-save'), findsOneWidget);
  });

  testWidgets('1024 x 600 mit Schrift 1,3 und Arabisch: die Frage läuft nicht '
      'über', (t) async {
    await _open(t, size: const Size(1024, 600), textScale: 1.3);
    await setSettings(t, (s) => s.copyWith(language: AppLanguage.ar));
    await _tap(t, 'allergen-reset');
    expect(_key('allergen-reset-question'), findsOneWidget);
    const screen = Rect.fromLTWH(0, 0, 1024, 600);
    final sheet = t.getRect(_key('allergen-sheet'));
    for (final key in [
      'allergen-reset-question',
      'allergen-reset-back',
      'allergen-reset-confirm',
    ]) {
      final r = t.getRect(_key(key));
      expect(screen.contains(r.topLeft), isTrue, reason: key);
      expect(screen.contains(r.bottomRight), isTrue, reason: key);
      expect(sheet.contains(r.topLeft), isTrue, reason: key);
      expect(sheet.contains(r.bottomRight), isTrue, reason: key);
    }
    expect(
      t.getRect(_key('allergen-reset-back')).height,
      greaterThanOrEqualTo(56),
    );
    expect(
      t.getRect(_key('allergen-reset-confirm')).height,
      greaterThanOrEqualTo(56),
    );
    expect(t.takeException(), isNull);
  });
}
