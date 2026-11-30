import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/catalog_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/sync_state_repository.dart';
import 'package:kassa/domain/allergen.dart';
import 'package:kassa/l10n/generated/l10n.dart';
import 'package:kassa/ui/allergen_texts.dart';
import 'package:kassa/ui/app_toggle.dart';
import 'package:kassa/ui/pressable.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_server.dart';
import '../support/items_pump.dart';
import '../support/kassa_pump.dart';
import '../support/pump.dart';

// Allergene unter "Artikel": die Zeile im Detail, das Blatt mit den 14
// Schaltern, die Buchstaben in der Liste.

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

String _text(WidgetTester t, String key) =>
    t.widget<Text>(find.byKey(Key(key))).data!;

Future<void> _tap(WidgetTester t, String key) async {
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

Future<void> _openSheet(WidgetTester t) => _tap(t, 'detail-allergens');

bool _on(WidgetTester t, String letter) => t
    .widget<AppToggle>(
      find.descendant(
        of: find.byKey(Key('allergen-toggle-$letter')),
        matching: find.byType(AppToggle),
      ),
    )
    .value;

Future<Set<String>?> _stored(WidgetTester t, String id) async =>
    (await catalogNow(t)).item(id).allergens;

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

String _saveLabel(WidgetTester t) => t
    .widget<Text>(
      find.descendant(
        of: find.byKey(const Key('allergen-save')),
        matching: find.byType(Text),
      ),
    )
    .data!;

void main() {
  testWidgets('Detail eines Artikels aus 1.14.0: Zeile "Allergene" mit '
      '"Nicht erfasst", direkt nach "Scharf"', (t) async {
    await pumpItems(t);
    await openItem(t, 'cola');
    expect(find.byKey(const Key('detail-allergens')), findsOneWidget);
    expect(find.text('Allergene'), findsOneWidget);
    expect(_text(t, 'detail-allergens-value'), 'Nicht erfasst');
    final spicy = t.getRect(find.byKey(const Key('toggle-spicy')));
    final row = t.getRect(find.byKey(const Key('detail-allergens')));
    expect(row.top, greaterThanOrEqualTo(spicy.bottom));
    expect(row.top - spicy.bottom, lessThan(16));
    expect(row.height, greaterThanOrEqualTo(56));
    // Die ganze Zeile ist tippbar, nicht nur der Wert.
    expect(t.widget(find.byKey(const Key('detail-allergens'))), isA<Pressable>());
    expect(row.width, greaterThan(300));
    expect(t.takeException(), isNull);
  });

  testWidgets('Blatt: 14 Schalter in der Reihenfolge A bis R, alle aus, Taste '
      'heißt "Speichern: keine Allergene", kein allergen-reset', (t) async {
    await pumpItems(t);
    await openItem(t, 'cola');
    await _openSheet(t);
    expect(find.byKey(const Key('allergen-sheet')), findsOneWidget);
    expect(find.byKey(const Key('allergen-back')), findsOneWidget);
    final tops = <double>[];
    for (final letter in allergenLetters) {
      expect(find.byKey(Key('allergen-toggle-$letter')), findsOneWidget);
      expect(_on(t, letter), isFalse, reason: letter);
      final r = t.getRect(find.byKey(Key('allergen-toggle-$letter')));
      expect(r.height, greaterThanOrEqualTo(56), reason: letter);
      tops.add(r.top);
    }
    expect(tops, [...tops]..sort());
    expect(find.text('Glutenhaltiges Getreide'), findsOneWidget);
    expect(find.text('Weichtiere'), findsOneWidget);
    expect(_saveLabel(t), 'Speichern: keine Allergene');
    expect(find.byKey(const Key('allergen-reset')), findsNothing);
    // Der Titel trägt den Namen des Artikels.
    expect(
      find.descendant(
        of: find.byKey(const Key('allergen-sheet')),
        matching: find.text('Cola 0,33 l'),
      ),
      findsOneWidget,
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('A, F und N an, Speichern: Detail zeigt "A, F, N", die Zeile der '
      'Liste zeigt "A, F, N", gespeichert ist {A, F, N}', (t) async {
    await pumpItems(t);
    await openItem(t, 'cola');
    await _openSheet(t);
    for (final l in ['A', 'F', 'N']) {
      await t.ensureVisible(find.byKey(Key('allergen-toggle-$l')));
      await _tap(t, 'allergen-toggle-$l');
      expect(_on(t, l), isTrue);
    }
    expect(_saveLabel(t), 'Speichern');
    expect(find.byKey(const Key('allergen-reset')), findsNothing);
    await _tap(t, 'allergen-save');
    expect(find.byKey(const Key('allergen-sheet')), findsNothing);
    expect(_text(t, 'detail-allergens-value'), 'A, F, N');
    expect(_text(t, 'row-allergens-cola'), 'A, F, N');
    expect(await _stored(t, 'cola'), {'A', 'F', 'N'});
    // Ein anderer Artikel zeigt nichts.
    expect(find.byKey(const Key('row-allergens-limonade')), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('kein Schalter an, Speichern: Detail zeigt "Keine", gespeichert '
      'ist die leere Menge, die Liste zeigt nichts', (t) async {
    await pumpItems(t);
    await openItem(t, 'cola');
    await _openSheet(t);
    await _tap(t, 'allergen-save');
    expect(find.byKey(const Key('allergen-sheet')), findsNothing);
    expect(_text(t, 'detail-allergens-value'), 'Keine');
    expect(await _stored(t, 'cola'), isNotNull);
    expect(await _stored(t, 'cola'), isEmpty);
    expect(find.byKey(const Key('row-allergens-cola')), findsNothing);
    // Wieder öffnen: "Keine" ist erfasst, also gibt es "Wieder auf nicht
    // erfasst".
    await _openSheet(t);
    expect(find.byKey(const Key('allergen-reset')), findsOneWidget);
  });

  testWidgets('erfasst {A}: Blatt startet mit A an; "Wieder auf nicht '
      'erfasst" → Detail zeigt "Nicht erfasst", gespeichert null', (t) async {
    await pumpItems(t);
    await containerOf(
      t,
    ).read(catalogRepositoryProvider).setItemAllergens('cola', {'A'});
    await openItem(t, 'cola');
    expect(_text(t, 'detail-allergens-value'), 'A');
    await _openSheet(t);
    expect(_on(t, 'A'), isTrue);
    expect(_on(t, 'B'), isFalse);
    expect(_saveLabel(t), 'Speichern');
    expect(find.text('Wieder auf nicht erfasst'), findsOneWidget);
    await _tap(t, 'allergen-reset');
    await _tap(t, 'allergen-reset-confirm');
    expect(find.byKey(const Key('allergen-sheet')), findsNothing);
    expect(_text(t, 'detail-allergens-value'), 'Nicht erfasst');
    expect(await _stored(t, 'cola'), isNull);
    expect(find.byKey(const Key('row-allergens-cola')), findsNothing);
  });

  testWidgets('Schalter ändern und Zurück, Android-Zurück oder Tipp daneben: '
      'nichts gespeichert, kein Eintrag "noch zu senden"', (t) async {
    await pumpItems(t);
    await _pair(t);
    await openItem(t, 'cola');
    expect(await _pendingChanges(t), 0);

    await _openSheet(t);
    await _tap(t, 'allergen-toggle-A');
    await _tap(t, 'allergen-back');
    expect(find.byKey(const Key('allergen-sheet')), findsNothing);

    await _openSheet(t);
    // Das Blatt startet wieder mit dem Stand des Artikels.
    expect(_on(t, 'A'), isFalse);
    await _tap(t, 'allergen-toggle-C');
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('allergen-sheet')), findsNothing);

    await _openSheet(t);
    await _tap(t, 'allergen-toggle-D');
    await t.tapAt(const Offset(4, 4));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('allergen-sheet')), findsNothing);

    expect(await _stored(t, 'cola'), isNull);
    expect(await _pendingChanges(t), 0);
    expect(_text(t, 'detail-allergens-value'), 'Nicht erfasst');
    // Die Seite darunter ist noch da.
    expect(find.byKey(const Key('detail-price')), findsOneWidget);
  });

  testWidgets('zwei schnelle Tipps auf Speichern: ein Eintrag "noch zu '
      'senden"', (t) async {
    late _CountingCatalog counting;
    await pumpItems(
      t,
      overrides: [
        ...await memoryOverrides(),
        catalogRepositoryProvider.overrideWith(
          (ref) => counting = _CountingCatalog(ref.watch(databaseProvider)),
        ),
      ],
    );
    await _pair(t);
    await openItem(t, 'cola');
    await _openSheet(t);
    await _tap(t, 'allergen-toggle-A');
    await t.tap(find.byKey(const Key('allergen-save')));
    await t.tap(find.byKey(const Key('allergen-save')));
    await t.pumpAndSettle();
    expect(counting.calls, [
      {'A'},
    ]);
    expect(await _pendingChanges(t), 1);
    expect(await _stored(t, 'cola'), {'A'});
    // Und die Seite darunter blieb stehen.
    expect(find.byKey(const Key('detail-price')), findsOneWidget);
  });

  testWidgets('Schreiben scheitert: Blatt bleibt, Satz steht da, Detail zeigt '
      'den alten Stand', (t) async {
    await pumpItems(
      t,
      overrides: [
        ...await memoryOverrides(),
        catalogRepositoryProvider.overrideWith(
          (ref) => _FailingCatalog(ref.watch(databaseProvider)),
        ),
      ],
    );
    await openItem(t, 'cola');
    await _openSheet(t);
    await _tap(t, 'allergen-toggle-A');
    expect(find.byKey(const Key('write-failed')), findsNothing);
    await _tap(t, 'allergen-save');
    expect(find.byKey(const Key('allergen-sheet')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('allergen-sheet')),
        matching: find.text('Das hat nicht geklappt. Bitte nochmal versuchen.'),
      ),
      findsOneWidget,
    );
    expect(_on(t, 'A'), isTrue);
    // Nach dem Scheitern lässt sich wieder tippen.
    await _tap(t, 'allergen-save');
    expect(find.byKey(const Key('allergen-sheet')), findsOneWidget);
    await _tap(t, 'allergen-back');
    expect(_text(t, 'detail-allergens-value'), 'Nicht erfasst');
    expect(await _stored(t, 'cola'), isNull);
  });

  testWidgets('1024 x 600 mit Schrift 1,3: R ist durch Rollen erreichbar, '
      '"Speichern" bleibt sichtbar, alle Tippflächen mindestens 48 dp', (
    t,
  ) async {
    await pumpItems(t, size: const Size(1024, 600), textScale: 1.3);
    await openItem(t, 'cola');
    await t.ensureVisible(find.byKey(const Key('detail-allergens')));
    await t.pumpAndSettle();
    await _openSheet(t);
    const screen = Rect.fromLTWH(0, 0, 1024, 600);
    final saveBefore = t.getRect(find.byKey(const Key('allergen-save')));
    expect(screen.contains(saveBefore.topLeft), isTrue);
    expect(screen.contains(saveBefore.bottomRight), isTrue);
    // Das Ende der Liste liegt zuerst unter der Taste, nach dem Rollen
    // darüber.
    await t.ensureVisible(find.byKey(const Key('allergen-toggle-R')));
    await t.pumpAndSettle();
    final r = t.getRect(find.byKey(const Key('allergen-toggle-R')));
    final save = t.getRect(find.byKey(const Key('allergen-save')));
    expect(r.bottom, lessThanOrEqualTo(save.top + 0.5));
    expect(r.top, greaterThanOrEqualTo(0));
    expect(save, saveBefore);
    for (final key in [
      'allergen-back',
      'allergen-save',
      for (final l in allergenLetters) 'allergen-toggle-$l',
    ]) {
      final rect = t.getRect(find.byKey(Key(key)));
      expect(rect.height, greaterThanOrEqualTo(48), reason: key);
      expect(rect.width, greaterThanOrEqualTo(48), reason: key);
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('Arabisch: Namen arabisch, Buchstaben und "A, F, N" von links '
      'nach rechts', (t) async {
    await pumpItems(t);
    await containerOf(
      t,
    ).read(catalogRepositoryProvider).setItemAllergens('cola', {'A', 'F', 'N'});
    await setSettings(t, (s) => s.copyWith(language: AppLanguage.ar));
    await selectCategory(t, 'getraenke');
    await t.tap(find.byKey(const Key('row-cola')));
    await t.pumpAndSettle();
    TextDirection dir(Finder f) => Directionality.of(t.element(f));
    expect(_text(t, 'detail-allergens-value'), 'A, F, N');
    expect(dir(find.byKey(const Key('detail-allergens-value'))), TextDirection.ltr);
    expect(_text(t, 'row-allergens-cola'), 'A, F, N');
    expect(dir(find.byKey(const Key('row-allergens-cola'))), TextDirection.ltr);
    expect(find.text('مسببات الحساسية'), findsOneWidget);
    await _openSheet(t);
    expect(find.text('حبوب تحتوي على الغلوتين'), findsOneWidget);
    expect(find.text('الصويا'), findsOneWidget);
    final letter = find.descendant(
      of: find.byKey(const Key('allergen-toggle-A')),
      matching: find.text('A'),
    );
    expect(letter, findsOneWidget);
    expect(dir(letter), TextDirection.ltr);
    // Der Buchstabe steht in der Zeile rechts vom Namen (Anfang einer Zeile
    // von rechts nach links).
    final name = find.descendant(
      of: find.byKey(const Key('allergen-toggle-A')),
      matching: find.text('حبوب تحتوي على الغلوتين'),
    );
    expect(t.getCenter(letter).dx, greaterThan(t.getCenter(name).dx));
    expect(t.takeException(), isNull);
  });

  testWidgets('jede der fünf Sprachen hat 14 Namen, keiner leer und keiner '
      'gleich dem Buchstaben', (t) async {
    for (final language in AppLanguage.values) {
      final l = await L10n.delegate.load(language.locale);
      final names = [for (final x in allergenLetters) allergenName(l, x)];
      expect(names, hasLength(14), reason: language.name);
      expect(names.toSet(), hasLength(14), reason: language.name);
      for (final x in allergenLetters) {
        final n = allergenName(l, x);
        expect(n.trim(), isNotEmpty, reason: '${language.name} $x');
        expect(n, isNot(x), reason: '${language.name} $x');
      }
      expect(allergenStateText(l, null), isNot(allergenStateText(l, {})));
      expect(allergenStateText(l, {'G', 'A'}), 'A, G');
    }
    final de = await L10n.delegate.load(AppLanguage.de.locale);
    for (final x in allergenLetters) {
      expect(allergenName(de, x), allergenNamesDe[x]);
    }
    expect(allergenName(de, 'Z'), 'Z');
  });
}
