// Die Bestellung am Handgerät (Stufe 4b-1, Task 13, Spec 5.3, 5.5): der
// Reiter "Karte", das Blatt "Neu" und "Bestellen", gegen eine echte Kassa
// mit Zentrale (Leitungen im Speicher). Preise kommen aus dem Stand der
// Kassa; "Bestellen" geht einmal und nur über HandheldDrafts.

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/money.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/handheld_draft_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/catalog.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/table_access.dart';
import 'package:kassa/features/handheld/handheld_drafts.dart';
import 'package:kassa/remote/command.dart';
import 'package:kassa/remote/remote_providers.dart';
import 'package:kassa/ui/primary_button.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../support/demo_fixtures.dart' as demo;
import '../../support/remote_harness.dart';

Finder _key(String k) => find.byKey(Key(k));

Finder _in(String key, String text) =>
    find.descendant(of: _key(key), matching: find.text(text));

Map<String, HandheldDraft> _drafts(WidgetTester t) =>
    handheldContainer(t).read(handheldDraftsProvider).drafts.value;

Catalog _menu(WidgetTester t) =>
    handheldContainer(t).read(mirrorProvider)!.catalog;

int _price(WidgetTester t, String itemId) =>
    _menu(t).item(itemId).priceCents;

String _textOf(WidgetTester t, String key) =>
    t.widget<Text>(_key(key)).data!;

/// Ob die große Taste [key] einen Tipp nimmt.
bool _enabled(WidgetTester t, String key) =>
    t.widget<PrimaryButton>(_key(key)).onPressed != null;

/// Öffnet Tisch [n] (oder eine andere Kachel [tile]).
Future<void> _open(WidgetTester t, {int n = 5, String? tile}) async {
  await t.tap(_key(tile ?? 'hh-table-$n'));
  await t.pumpAndSettle();
  expect(_key('handheld-order'), findsOneWidget);
  expect(_key('hh-tab-menu'), findsOneWidget);
}

/// Wählt die Kategorie [cat] und tippt auf den Artikel [id].
Future<void> _tapItem(WidgetTester t, String cat, String id) async {
  await t.tap(_key('hh-cat-$cat'));
  await t.pump();
  await t.ensureVisible(_key('hh-item-$id'));
  await t.pump();
  await t.tap(_key('hh-item-$id'), warnIfMissed: false);
  await t.pump();
}

/// Eine Runde an der Kassa.
Future<Order> _round(
  WidgetTester t,
  RegisterUnderTest r,
  int number, {
  String who = 'Anna',
  OrderKind kind = OrderKind.table,
  Cart? lines,
}) => handheldRun(
  t,
  r.placeAtRegister(
    orderId: '${kind.wire}-$number',
    kind: kind,
    number: number,
    roundId: 'runde-${kind.wire}-$number',
    lines: lines ?? const Cart.empty().add(demo.cola),
    staff: switch (who) {
      'Anna' => r.anna,
      'Ben' => r.ben,
      _ => r.chef,
    },
  ),
);

Future<void> _atRegister(WidgetTester t, Future<void> Function() change) =>
    handheldRun(t, change());

Future<void> _setPrice(RegisterUnderTest r, String itemId, int cents) => r
    .container
    .read(catalogRepositoryProvider)
    .updateItem(itemId, priceCents: cents);

Future<void> _soldOut(RegisterUnderTest r, String itemId) => r.container
    .read(soldOutRepositoryProvider)
    .mark(itemId, staff: r.chef);

Future<void> _lock(RegisterUnderTest r, String orderId) =>
    (r.db.update(r.db.orderRows)..where((o) => o.id.equals(orderId))).write(
      const OrderRowsCompanion(lockedByPaymentId: Value('zahlung-1')),
    );


/// "Neu" am Handgerät, dessen Schreiben auf Wunsch scheitert (eine volle
/// Platte): beim Merken des Auftrags ([failPending], vor dem Senden) oder
/// beim Löschen nach "bestellt" ([failDelete], nach dem Senden).
class _FlakyDrafts extends HandheldDraftRepository {
  _FlakyDrafts(super.db, super.clock);

  static bool failPending = false;
  static bool failDelete = false;

  @override
  Future<void> setPending(String place, {required String commandId}) async {
    if (failPending) throw StateError('Platte voll');
    return super.setPending(place, commandId: commandId);
  }

  @override
  Future<void> delete(String place) async {
    if (failDelete) throw StateError('Platte voll');
    return super.delete(place);
  }
}

final _flaky = [
  handheldDraftRepositoryProvider.overrideWith(
    (ref) => _FlakyDrafts(ref.watch(databaseProvider), ref.watch(clockProvider)),
  ),
];

/// Tippt "Bestellen", während das Löschen von "Neu" am Gerät scheitert (die
/// Kassa antwortet ok), und wartet, bis die Antwort da ist.
Future<void> _placeDeleteFails(WidgetTester t) async {
  _FlakyDrafts.failPending = false;
  _FlakyDrafts.failDelete = true;
  try {
    await _place(t);
  } finally {
    _FlakyDrafts.failDelete = false;
  }
}

/// Ein Neustart der App, so weit er "Neu" betrifft: ein neues
/// [HandheldDrafts] auf derselben Datenbank des Handgeräts (ohne die
/// scheiternde Platte), an derselben Verbindung, geladen.
Future<HandheldDrafts> _restart(WidgetTester t) async {
  final c = handheldContainer(t);
  final again = HandheldDrafts(
    repo: HandheldDraftRepository(
      c.read(databaseProvider),
      c.read(clockProvider),
    ),
    client: c.read(handheldClientProvider),
    uuid: const Uuid(),
  );
  await handheldRun(t, again.load());
  return again;
}

/// Die Zeile in handheld_drafts an [place], wie sie in der Datenbank steht.
Future<StoredDraft?> _storedDraft(WidgetTester t, String place) {
  final c = handheldContainer(t);
  return HandheldDraftRepository(
    c.read(databaseProvider),
    c.read(clockProvider),
  ).find(place);
}

/// Tisch 5 an der Kassa.
Future<Order> _table5(WidgetTester t, RegisterUnderTest r) async =>
    (await handheldRun(t, r.orders.openForHandhelds())).firstWhere(
      (o) => o.number == 5 && o.kind == OrderKind.table,
    );

/// Lässt die Uhren laufen, bis [check] gilt.
Future<void> _until(WidgetTester t, bool Function() check) async {
  for (var i = 0; i < 200 && !check(); i++) {
    await handheldTick(t);
  }
  expect(check(), isTrue, reason: 'kam nicht');
  await t.pump();
}

/// Tippt "Bestellen" und wartet, bis die Antwort da ist (die Taste sagt
/// nicht mehr "Wird gesendet …").
Future<void> _place(WidgetTester t) async {
  await t.tap(_key('hh-place'));
  await t.pump();
  for (var i = 0; i < 200; i++) {
    if (find.text('Wird gesendet …').evaluate().isEmpty) break;
    await handheldTick(t);
  }
  await t.pumpAndSettle();
}

void main() {
  testWidgets(
    'Tipp auf "Teigtaschen": der Balken zeigt "1 Artikel" und den Preis der '
    'Kassa; zweiter Tipp: 2; die Kachel zeigt die Menge',
    (t) async {
      final register = await startRegister(t);
      await startLoggedInHandheld(t, register);
      await _open(t);
      expect(_key('hh-order-bar'), findsOneWidget);
      expect(_enabled(t, 'hh-place'), isFalse, reason: 'leeres Neu');

      await _tapItem(t, 'snacks', 'teigtaschen');
      expect(_textOf(t, 'hh-order-count'), '1 Artikel');
      expect(
        _textOf(t, 'hh-order-total'),
        formatEuro(_price(t, 'teigtaschen')),
      );
      expect(_in('hh-item-teigtaschen', '1'), findsOneWidget);
      expect(_enabled(t, 'hh-place'), isTrue);

      await t.tap(_key('hh-item-teigtaschen'));
      await t.pump();
      expect(_textOf(t, 'hh-order-count'), '2 Artikel');
      expect(
        _textOf(t, 'hh-order-total'),
        formatEuro(2 * _price(t, 'teigtaschen')),
      );
      expect(_in('hh-item-teigtaschen', '2'), findsOneWidget);
      // Im Speicher und in der Datenbank des Handgeräts.
      final d = _drafts(t)['table:5']!;
      expect(d.cart.lines.single.quantity, 2);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    'Artikel mit Extras: der ganze Bildschirm zeigt die Gruppen; "Übernehmen" '
    'ist gesperrt, bis die Pflichtgruppe gewählt ist; "Zurück" legt nichts in '
    '"Neu"',
    (t) async {
      final register = await startRegister(t);
      await startLoggedInHandheld(t, register);
      await _open(t);
      await _tapItem(t, 'bowls', 'huhn-bowl');
      await t.pumpAndSettle();
      expect(_key('hh-modifier'), findsOneWidget);
      expect(_key('hh-order-bar'), findsNothing);
      final template = _menu(t).templateOf(_menu(t).item('huhn-bowl'))!;
      for (final g in template.groups) {
        await t.scrollUntilVisible(
          _key('group-${g.id}'),
          100,
          scrollable: find.descendant(
            of: _key('hh-modifier'),
            matching: find.byType(Scrollable),
          ),
        );
        expect(_key('group-${g.id}'), findsOneWidget);
      }
      // "Basis" hat keine Vorgabe: gesperrt.
      expect(_enabled(t, 'hh-modifier-apply'), isFalse);
      await t.tap(_key('hh-modifier-back'));
      await t.pumpAndSettle();
      expect(_key('hh-modifier'), findsNothing);
      expect(_drafts(t).containsKey('table:5'), isFalse);

      await _tapItem(t, 'bowls', 'huhn-bowl');
      await t.pumpAndSettle();
      final basis = template.groups.firstWhere((g) => g.name == 'Basis');
      final reis = basis.options.firstWhere((o) => o.name == 'Reis');
      await t.scrollUntilVisible(
        _key('opt-${reis.id}'),
        100,
        scrollable: find.descendant(
          of: _key('hh-modifier'),
          matching: find.byType(Scrollable),
        ),
      );
      await t.tap(_key('opt-${reis.id}'));
      await t.pump();
      expect(_enabled(t, 'hh-modifier-apply'), isTrue);
      expect(
        t.getRect(_key('hh-modifier-apply')).height,
        greaterThanOrEqualTo(56),
      );
      await t.tap(_key('hh-modifier-apply'));
      await t.pumpAndSettle();
      expect(_key('hh-modifier'), findsNothing);
      final line = _drafts(t)['table:5']!.cart.lines.single;
      expect(line.item.id, 'huhn-bowl');
      expect(line.options.map((o) => o.name), contains('Reis'));
      expect(_textOf(t, 'hh-order-count'), '1 Artikel');
      expect(_textOf(t, 'hh-order-total'), formatEuro(line.goodsCents + line.depositCents));
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    'die Namen der Speisekarte stehen in der Sprache des Geräts: das '
    'Wörterbuch kommt aus dem Stand der Kassa und folgt jeder Änderung',
    (t) async {
      final register = await startRegister(t);
      await _atRegister(
        t,
        () => register.container.read(translationRepositoryProvider).upsert({
          'Teigtaschen': {'en': 'Dumplings'},
        }),
      );
      await startLoggedInHandheld(
        t,
        register,
        prepare: (c) async {
          final s = c.read(settingsRepositoryProvider);
          await s.save((await s.current()).copyWith(language: AppLanguage.en));
        },
      );
      await _open(t);
      await t.tap(_key('hh-cat-snacks'));
      await handheldUntil(t, _in('hh-item-teigtaschen', 'Dumplings'));

      await _atRegister(
        t,
        () => register.container.read(translationRepositoryProvider).upsert({
          'Teigtaschen': {'en': 'Gyoza'},
        }),
      );
      await handheldUntil(t, _in('hh-item-teigtaschen', 'Gyoza'));
      expect(_in('hh-item-teigtaschen', 'Dumplings'), findsNothing);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    'ausverkaufter Artikel nimmt keinen Tipp; wird er an der Kassa wieder '
    'freigegeben, nimmt er ihn nach einem Pump',
    (t) async {
      final register = await startRegister(t);
      await _atRegister(t, () => _soldOut(register, 'teigtaschen'));
      await startLoggedInHandheld(t, register);
      await _open(t);
      await _tapItem(t, 'snacks', 'teigtaschen');
      expect(_in('hh-item-teigtaschen', 'Ausverkauft'), findsOneWidget);
      expect(_drafts(t).containsKey('table:5'), isFalse);

      await _atRegister(
        t,
        () => register.container
            .read(soldOutRepositoryProvider)
            .clear('teigtaschen'),
      );
      await handheldUntil(
        t,
        find.descendant(
          of: _key('hh-item-teigtaschen'),
          matching: find.text(formatEuro(_price(t, 'teigtaschen'))),
        ),
      );
      await t.pump();
      await t.tap(_key('hh-item-teigtaschen'));
      await t.pump();
      expect(_drafts(t)['table:5']!.cart.lines.single.quantity, 1);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    'Blatt "Neu": Plus, Minus bis 1, "Entfernen" mit "Rückgängig"; mit '
    'Gängen: Gang 2 wählen, die Zeile trägt Gang 2',
    (t) async {
      final register = await startRegister(t);
      await startLoggedInHandheld(t, register);
      await _open(t);
      await _tapItem(t, 'snacks', 'teigtaschen');
      await _tapItem(t, 'snacks', 'edamame');
      final lines = _drafts(t)['table:5']!.cart.lines;
      final teig = lines.firstWhere((l) => l.item.id == 'teigtaschen').lineId;
      final eda = lines.firstWhere((l) => l.item.id == 'edamame').lineId;

      await t.tap(_key('hh-new-open'));
      await t.pumpAndSettle();
      expect(_key('hh-new-sheet'), findsOneWidget);
      // "Bestellen" bleibt ganz zu sehen.
      final place = t.getRect(_key('hh-place'));
      expect(place.bottom, lessThanOrEqualTo(640));
      expect(place.height, greaterThanOrEqualTo(64));

      int qty(String id) => _drafts(t)['table:5']!.cart.lines
          .firstWhere((l) => l.lineId == id)
          .quantity;
      await t.tap(_key('hh-line-plus-$teig'));
      await t.pump();
      expect(qty(teig), 2);
      expect(_in('hh-line-$teig', '2'), findsOneWidget);
      await t.tap(_key('hh-line-minus-$teig'));
      await t.pump();
      expect(qty(teig), 1);
      // Minus geht bis 1, nicht weiter.
      await t.tap(_key('hh-line-minus-$teig'), warnIfMissed: false);
      await t.pump();
      expect(qty(teig), 1);

      await t.tap(_key('hh-line-remove-$eda'));
      await t.pump();
      expect(_key('hh-line-$eda'), findsNothing);
      expect(_key('undo-toast'), findsOneWidget);
      // "Rückgängig" ist am Handgerät eine Tippfläche wie jede andere.
      for (final k in ['undo']) {
        expect(t.getRect(_key(k)).height, greaterThanOrEqualTo(56), reason: k);
      }
      expect(_textOf(t, 'hh-order-count'), '1 Artikel');
      await t.tap(_key('undo'));
      await t.pump();
      expect(_key('hh-line-$eda'), findsOneWidget);
      expect(_drafts(t)['table:5']!.cart.lines.length, 2);
      expect(_key('undo-toast'), findsNothing);

      // Gänge sind an der Kassa an: "Nächster Gang", danach Gang 2.
      await t.ensureVisible(_key('hh-next-course'));
      await t.tap(_key('hh-next-course'));
      await t.pump();
      expect(_key('hh-course-2'), findsOneWidget);
      expect(find.text('2. Gang'), findsOneWidget);
      expect(
        t.getRect(_key('hh-next-course')).height,
        greaterThanOrEqualTo(56),
      );
      await t.tap(_key('hh-new-close'));
      await t.pumpAndSettle();
      expect(_key('hh-new-sheet'), findsNothing);
      await _tapItem(t, 'snacks', 'pommes');
      final pommes = _drafts(t)['table:5']!.cart.lines.firstWhere(
        (l) => l.item.id == 'pommes',
      );
      expect(pommes.course, 2);
      await t.tap(_key('hh-new-open'));
      await t.pumpAndSettle();
      expect(_key('hh-line-${pommes.lineId}'), findsOneWidget);
      // Tippflächen am Handgerät: mindestens 56 dp.
      for (final k in [
        'hh-line-plus-$teig',
        'hh-line-minus-$teig',
        'hh-line-remove-$teig',
        'hh-new-close',
      ]) {
        expect(t.getRect(_key(k)).height, greaterThanOrEqualTo(56), reason: k);
      }
      expect(t.takeException(), isNull);
      await t.pump(const Duration(seconds: 8));
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    '"Bestellen": "Wird gesendet …", dann die Tische mit "Tisch 5: '
    'bestellt."; an der Kassa steht die Runde mit Anna als Person und ein '
    'Küchenbon; "Neu" ist leer',
    (t) async {
      final register = await startRegister(t);
      await startLoggedInHandheld(t, register);
      await _open(t);
      await _tapItem(t, 'snacks', 'teigtaschen');
      await _tapItem(t, 'snacks', 'teigtaschen');
      final printed = register.printer.calls.length;
      await t.tap(_key('hh-place'));
      await t.pump();
      expect(find.text('Wird gesendet …'), findsOneWidget);
      expect(_enabled(t, 'hh-place'), isFalse);

      await handheldUntil(t, _key('handheld-tables'));
      await t.pump();
      expect(_key('hh-placed'), findsOneWidget);
      expect(find.text('Tisch 5: bestellt.'), findsOneWidget);
      final order = (await handheldRun(t, register.orders.openForHandhelds()))
          .firstWhere((o) => o.kind == OrderKind.table && o.number == 5);
      expect(order.ownerName, 'Anna');
      expect(order.lines.single.staffName, 'Anna');
      expect(order.lines.single.orderedQuantity, 2);
      expect(order.lines.single.snapshot.name, 'Teigtaschen');
      await handheldRun(t, register.untilPrinted());
      expect(
        register.printer.calls.skip(printed).where(
          (c) => c.startsWith('ticket:'),
        ),
        isNotEmpty,
      );
      expect(_drafts(t).containsKey('table:5'), isFalse);
      // Der Satz geht wieder weg.
      await t.pump(const Duration(seconds: 3));
      await t.pumpAndSettle();
      expect(_key('hh-placed'), findsNothing);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets('zweimal schnell auf "Bestellen": eine Runde', (t) async {
    final register = await startRegister(t);
    await startLoggedInHandheld(t, register);
    await _open(t);
    await _tapItem(t, 'snacks', 'teigtaschen');
    final before = register.runner.runs.length;
    await t.tap(_key('hh-place'));
    await t.tap(_key('hh-place'), warnIfMissed: false);
    await t.pump();
    await t.tap(_key('hh-place'), warnIfMissed: false);
    await handheldUntil(t, _key('handheld-tables'));
    await t.pumpAndSettle();
    for (var i = 0; i < 10; i++) {
      await handheldTick(t);
    }
    expect(register.runner.runs.length - before, 1);
    final order = (await handheldRun(t, register.orders.openForHandhelds()))
        .firstWhere((o) => o.number == 5);
    expect(order.lines.map((l) => l.round).toSet(), {1});
    expect(order.lines.single.orderedQuantity, 1);
    expect(t.takeException(), isNull);
    await t.pump(const Duration(seconds: 3));
    await endHandheldApp(t, register);
  });

  testWidgets(
    'der Preis ändert sich an der Kassa, während "Neu" gefüllt ist: der '
    'Balken zeigt nach einem Pump den neuen Preis; kommt menuChanged zurück, '
    'steht der Satz, und der nächste Tipp bestellt',
    (t) async {
      final register = await startRegister(t);
      await startLoggedInHandheld(t, register);
      await _open(t);
      await _tapItem(t, 'snacks', 'teigtaschen');
      expect(_textOf(t, 'hh-order-total'), formatEuro(650));

      await _atRegister(t, () => _setPrice(register, 'teigtaschen', 700));
      await handheldUntil(
        t,
        find.descendant(
          of: _key('hh-order-bar'),
          matching: find.text(formatEuro(700)),
        ),
      );
      expect(_textOf(t, 'hh-order-total'), formatEuro(700));

      // Die Kassa ändert den Preis genau, während der Auftrag unterwegs ist.
      register.runner.beforeRun = () => _setPrice(register, 'teigtaschen', 720);
      await _place(t);
      expect(_key('handheld-order'), findsOneWidget);
      expect(
        find.text(
          'Die Speisekarte hat sich geändert. Bitte ansehen und noch einmal '
          'bestellen.',
        ),
        findsOneWidget,
      );
      expect(_key('hh-order-message'), findsOneWidget);
      await handheldUntil(
        t,
        find.descendant(
          of: _key('hh-order-bar'),
          matching: find.text(formatEuro(720)),
        ),
      );
      expect(_drafts(t)['table:5']!.cart.lines.single.quantity, 1);

      await _place(t);
      expect(_key('handheld-tables'), findsOneWidget);
      expect(find.text('Tisch 5: bestellt.'), findsOneWidget);
      final order = (await handheldRun(t, register.orders.openForHandhelds()))
          .firstWhere((o) => o.number == 5);
      expect(order.lines.single.unitPriceCents, 720);
      expect(t.takeException(), isNull);
      await t.pump(const Duration(seconds: 3));
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    '"Tisch 5: bestellt." erscheint genau einmal: nicht nach Abmelden und '
    'neuer Anmeldung',
    (t) async {
      final register = await startRegister(t);
      await startLoggedInHandheld(t, register);
      await _open(t);
      await _tapItem(t, 'snacks', 'teigtaschen');
      await _place(t);
      expect(_key('hh-placed'), findsOneWidget);
      await t.pump(const Duration(seconds: 3));
      await t.pumpAndSettle();
      expect(_key('hh-placed'), findsNothing);

      // Ben meldet sich an, nachdem Anna sich selbst abgemeldet hat.
      await t.tap(_key('hh-logout'));
      await handheldUntil(t, _key('handheld-pin'));
      await t.pumpAndSettle();
      await enterHandheldPin(t, benPin);
      await handheldUntil(t, _key('handheld-tables'));
      await t.pump();
      expect(_key('hh-placed'), findsNothing);
      expect(find.text('Tisch 5: bestellt.'), findsNothing);

      expect(t.takeException(), isNull);
      await t.pump(const Duration(seconds: 3));
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    'scheitert das Merken vor dem Senden: "Wird gesendet …" endet, der Satz '
    'für failed steht da, "Neu" bleibt, nichts ging an die Kassa',
    (t) async {
      _FlakyDrafts.failPending = false;
      _FlakyDrafts.failDelete = false;
      final register = await startRegister(t);
      await startLoggedInHandheld(t, register, extraOverrides: _flaky);
      await _open(t);
      await _tapItem(t, 'snacks', 'teigtaschen');
      final runs = register.runner.runs.length;
      _FlakyDrafts.failPending = true;
      await t.tap(_key('hh-place'));
      for (var i = 0; i < 20; i++) {
        await handheldTick(t);
      }
      await t.pumpAndSettle();
      _FlakyDrafts.failPending = false;
      expect(find.text('Wird gesendet …'), findsNothing);
      expect(
        _in(
          'hh-order-message',
          'Die Kassa konnte das nicht speichern. Bitte noch einmal.',
        ),
        findsOneWidget,
      );
      expect(_drafts(t)['table:5']!.cart.lines.single.item.id, 'teigtaschen');
      expect(_drafts(t)['table:5']!.inDoubt, isFalse);
      expect(register.runner.runs.length, runs);
      expect(_enabled(t, 'hh-place'), isTrue);
      expect(t.takeException(), isNull);

      // Der nächste Tipp bestellt (einmal).
      await _place(t);
      expect(find.text('Tisch 5: bestellt.'), findsOneWidget);
      expect(register.runner.runs.length, runs + 1);
      await t.pump(const Duration(seconds: 3));
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    'scheitert das Löschen am Gerät, nachdem die Kassa bestellt hat: '
    '"Tisch 5: bestellt." steht, an der Kassa genau eine Runde; nach einem '
    'Neustart ist "Neu" an Tisch 5 leer und nicht in Zweifel, an der Kassa '
    'bleibt es bei einer Runde',
    (t) async {
      final register = await startRegister(t);
      await startLoggedInHandheld(t, register, extraOverrides: _flaky);
      await _open(t);
      await _tapItem(t, 'snacks', 'teigtaschen');
      final runs = register.runner.runs.length;
      await _placeDeleteFails(t);
      expect(_key('handheld-tables'), findsOneWidget);
      expect(find.text('Tisch 5: bestellt.'), findsOneWidget);
      expect(_key('hh-order-message'), findsNothing);
      expect(_drafts(t).containsKey('table:5'), isFalse);
      expect(register.runner.runs.length, runs + 1);
      expect((await _table5(t, register)).rounds, hasLength(1));
      await t.pump(const Duration(seconds: 3));

      // Neustart: die übrig gebliebene Zeile wird mit der Kassa geklärt
      // (ask, nie ein neues Senden) und verschwindet.
      final again = await _restart(t);
      await _until(t, () => again.drafts.value['table:5'] == null);
      for (var i = 0; i < 20; i++) {
        await handheldTick(t);
      }
      expect(again.drafts.value.containsKey('table:5'), isFalse);
      expect(await handheldRun(t, _storedDraft(t, 'table:5')), isNull);
      expect(register.runner.runs.length, runs + 1);
      final order = await _table5(t, register);
      expect(order.rounds, hasLength(1));
      expect(order.lines.single.orderedQuantity, 1);
      again.dispose();
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    'scheitert das Löschen nach "bestellt" und legt der Kellner danach zwei '
    'neue Artikel in "Neu": nach einem Neustart sind sie noch da und lassen '
    'sich bestellen (zwei Runden, die zweite mit genau den zwei Artikeln)',
    (t) async {
      final register = await startRegister(t);
      await startLoggedInHandheld(t, register, extraOverrides: _flaky);
      await _open(t);
      await _tapItem(t, 'snacks', 'teigtaschen');
      final runs = register.runner.runs.length;
      await _placeDeleteFails(t);
      expect(find.text('Tisch 5: bestellt.'), findsOneWidget);
      await t.pump(const Duration(seconds: 3));
      await t.pumpAndSettle();

      await _open(t);
      await _tapItem(t, 'snacks', 'edamame');
      await _tapItem(t, 'snacks', 'pommes');
      for (var i = 0; i < 5; i++) {
        await handheldTick(t);
      }
      expect(
        _drafts(t)['table:5']!.cart.lines.map((l) => l.item.id),
        ['edamame', 'pommes'],
      );

      final again = await _restart(t);
      for (var i = 0; i < 40; i++) {
        await handheldTick(t);
      }
      final kept = again.drafts.value['table:5']!;
      expect(kept.inDoubt, isFalse);
      expect(kept.cart.lines.map((l) => l.item.id), ['edamame', 'pommes']);
      expect(register.runner.runs.length, runs + 1);

      final outcome = await handheldRun(
        t,
        again.place('table:5', const RemotePlace.table(5)),
      );
      expect(outcome, isA<Placed>());
      expect(register.runner.runs.length, runs + 2);
      final order = await _table5(t, register);
      expect(order.rounds, hasLength(2));
      expect(order.rounds.first.lines.map((l) => l.snapshot.itemId), [
        'teigtaschen',
      ]);
      expect(
        order.rounds.last.lines.map(
          (l) => (l.snapshot.itemId, l.orderedQuantity),
        ),
        unorderedEquals([('edamame', 1), ('pommes', 1)]),
      );
      again.dispose();
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    '"Nach jeder Bestellung abmelden": scheitert das Löschen nach "bestellt", '
    'steht trotzdem die PIN',
    (t) async {
      final register = await startRegister(t);
      await _atRegister(
        t,
        () async => register.settings.save(
          (await register.settings.current()).copyWith(logoutAfterOrder: true),
        ),
      );
      await startLoggedInHandheld(t, register, extraOverrides: _flaky);
      await _open(t);
      await _tapItem(t, 'snacks', 'teigtaschen');
      final runs = register.runner.runs.length;
      _FlakyDrafts.failDelete = true;
      await t.tap(_key('hh-place'));
      await handheldUntil(t, _key('handheld-pin'));
      _FlakyDrafts.failDelete = false;
      await t.pumpAndSettle();
      expect(_key('handheld-order'), findsNothing);
      expect(handheldContainer(t).read(clientStateProvider).staff, isNull);
      expect(register.runner.runs.length, runs + 1);
      expect((await _table5(t, register)).rounds, hasLength(1));
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  // Je eine Ablehnung der Kassa: der Satz steht unten, "Neu" bleibt.
  for (final (name, sentence) in [
    ('notYours', 'Tisch 5 gehört Ben.'),
    ('locked', 'An Tisch 5 läuft eine Kartenzahlung.'),
    ('soldOut', 'Ausverkauft: Teigtaschen.'),
    ('blocked', 'Ausverkauft: Teigtaschen.'),
    ('changed', 'Der Tisch hat sich geändert.'),
    ('failed', 'Die Kassa konnte das nicht speichern. Bitte noch einmal.'),
  ]) {
    testWidgets('$name: "$sentence", "Neu" bleibt', (t) async {
      final register = await startRegister(t);
      if (name == 'notYours') {
        await _atRegister(
          t,
          () async => register.settings.save(
            (await register.settings.current()).copyWith(
              tableAccess: TableAccess.own,
            ),
          ),
        );
      }
      if (name == 'locked') await _round(t, register, 5);
      if (name == 'changed') {
        await _round(t, register, 1, kind: OrderKind.counter);
      }
      await startLoggedInHandheld(t, register);
      await _open(t, tile: name == 'changed' ? 'hh-counter-1' : null);
      await _tapItem(t, 'snacks', 'teigtaschen');
      final place = name == 'changed' ? 'order:counter-1' : 'table:5';
      switch (name) {
        case 'notYours':
          // Ben bestellt an der Kassa an Tisch 5, während Anna tippt.
          await _round(t, register, 5, who: 'Ben');
          await _until(
            t,
            () => handheldContainer(
              t,
            ).read(mirrorProvider)!.orders.any((o) => o.number == 5),
          );
        case 'locked':
          await _atRegister(t, () => _lock(register, 'table-5'));
        case 'soldOut':
          register.runner.beforeRun = () => _soldOut(register, 'teigtaschen');
        case 'blocked':
          await _atRegister(t, () => _soldOut(register, 'teigtaschen'));
          await _until(
            t,
            () => handheldContainer(
              t,
            ).read(mirrorProvider)!.soldOut.contains('teigtaschen'),
          );
        case 'changed':
          register.runner.beforeRun = () =>
              (register.db.update(register.db.orderRows)
                    ..where((o) => o.id.equals('counter-1')))
                  .write(
                    OrderRowsCompanion(
                      state: Value(OrderState.closed.wire),
                      closedAt: Value(DateTime(2026, 11, 17, 18, 30)),
                    ),
                  );
        case 'failed':
          register.handhelds.beforeSaveAnswer = () async =>
              throw StateError('Platte voll');
      }
      final runs = register.runner.runs.length;
      await _place(t);
      expect(_key('handheld-order'), findsOneWidget);
      expect(_in('hh-order-message', sentence), findsOneWidget);
      expect(_drafts(t)[place]!.cart.lines.single.item.id, 'teigtaschen');
      expect(_drafts(t)[place]!.inDoubt, isFalse);
      if (name == 'blocked') {
        // Nichts ging an die Kassa; die Zeile in "Neu" ist markiert.
        expect(register.runner.runs.length, runs);
        await t.pumpAndSettle();
        expect(_key('hh-new-sheet'), findsOneWidget);
        final lineId = _drafts(t)[place]!.cart.lines.single.lineId;
        expect(_key('hh-line-soldout-$lineId'), findsOneWidget);
      } else {
        expect(register.runner.runs.length, runs + 1);
      }
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    });
  }

  testWidgets(
    '"Nach jeder Bestellung abmelden": nach "bestellt" steht die PIN; nach '
    'einer Ablehnung nicht',
    (t) async {
      final register = await startRegister(t);
      await _atRegister(
        t,
        () async => register.settings.save(
          (await register.settings.current()).copyWith(logoutAfterOrder: true),
        ),
      );
      await startLoggedInHandheld(t, register);
      await _open(t);
      await _tapItem(t, 'snacks', 'teigtaschen');
      register.handhelds.beforeSaveAnswer = () async =>
          throw StateError('Platte voll');
      await _place(t);
      expect(_key('handheld-order'), findsOneWidget);
      expect(_key('handheld-pin'), findsNothing);

      await t.tap(_key('hh-place'));
      await handheldUntil(t, _key('handheld-pin'));
      await t.pumpAndSettle();
      expect(_key('handheld-order'), findsNothing);
      expect(
        handheldContainer(t).read(clientStateProvider).staff,
        isNull,
      );
      final order = (await handheldRun(t, register.orders.openForHandhelds()))
          .firstWhere((o) => o.number == 5);
      expect(order.lines.single.staffName, 'Anna');
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    '"+ Bestellung an der Theke": nach "Bestellen" steht "Theke 3: bestellt."',
    (t) async {
      final register = await startRegister(t);
      await _round(t, register, 1, kind: OrderKind.counter);
      await _round(t, register, 2, kind: OrderKind.counter);
      await startLoggedInHandheld(t, register);
      await t.ensureVisible(_key('hh-counter-new'));
      await _open(t, tile: 'hh-counter-new');
      expect(find.text('Bestellung an der Theke'), findsWidgets);
      await _tapItem(t, 'snacks', 'teigtaschen');
      expect(_drafts(t)['counter:new']!.cart.lines, hasLength(1));
      await _place(t);
      expect(_key('handheld-tables'), findsOneWidget);
      expect(find.text('Theke 3: bestellt.'), findsOneWidget);
      expect(_drafts(t).containsKey('counter:new'), isFalse);
      expect(t.takeException(), isNull);
      await t.pump(const Duration(seconds: 3));
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    'nirgends am Handgerät gibt es Rabatt, freien Betrag, Pfand zurück, '
    'Gutschein, "Sofort kassieren" oder eine Zahl-Taste',
    (t) async {
      final register = await startRegister(t);
      await _round(t, register, 5);
      await startLoggedInHandheld(t, register);

      void none() {
        for (final word in [
          'Rabatt',
          'Freier Betrag',
          'Pfand zurück',
          'Gutschein',
          'Sofort kassieren',
          'Zahlen',
          'Bar',
          'Kassieren',
        ]) {
          expect(find.textContaining(word), findsNothing, reason: word);
        }
        for (final k in [
          'pay-order',
          'instant-sale',
          'discount',
          'open-amount',
          'deposit-return',
          'voucher',
          'pay-cash',
          'pay-card',
        ]) {
          expect(_key(k), findsNothing, reason: k);
        }
      }

      none();
      await _open(t);
      none();
      await _tapItem(t, 'snacks', 'teigtaschen');
      await t.tap(_key('hh-new-open'));
      await t.pumpAndSettle();
      none();
      await t.tap(_key('hh-new-close'));
      await t.pumpAndSettle();
      await _tapItem(t, 'bowls', 'huhn-bowl');
      await t.pumpAndSettle();
      none();
      await t.tap(_key('hh-modifier-back'));
      await t.pumpAndSettle();
      await t.tap(_key('hh-tab-ordered'));
      await t.pumpAndSettle();
      none();
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  for (final language in AppLanguage.values) {
    testWidgets(
      '360 x 640, Schrift 1,3, ${language.name}, 40 Artikel: kein Überlauf, '
      'hh-place ist immer ganz sichtbar',
      (t) async {
        final register = await startRegister(t);
        // 40 Artikel in "Snacks", mit langen Namen.
        await _atRegister(t, () async {
          final repo = register.container.read(catalogRepositoryProvider);
          final c = (await repo.current())!;
          await repo.importCatalog(
            Catalog(
              business: c.business,
              categories: c.categories,
              templates: c.templates,
              items: [
                ...c.items,
                for (var i = 0; i < 40; i++)
                  Item(
                    id: 'extra-$i',
                    name: 'Hausgemachte Frühlingsrolle Nummer $i mit Sauce',
                    priceCents: 1000 + i * 10,
                    categoryId: 'snacks',
                    taxRate: c.items.first.taxRate,
                    position: 100 + i,
                  ),
              ],
            ),
          );
        });
        await startLoggedInHandheld(
          t,
          register,
          textScale: 1.3,
          prepare: (c) async {
            final s = c.read(settingsRepositoryProvider);
            await s.save((await s.current()).copyWith(language: language));
          },
        );
        await _open(t);
        await t.tap(_key('hh-cat-snacks'));
        await t.pumpAndSettle();
        await t.tap(_key('hh-item-teigtaschen'));
        await t.pump();

        void placeVisible() {
          final r = t.getRect(_key('hh-place'));
          expect(r.top, greaterThanOrEqualTo(0));
          expect(r.bottom, lessThanOrEqualTo(640));
          expect(r.left, greaterThanOrEqualTo(0));
          expect(r.right, lessThanOrEqualTo(360));
          expect(r.height, greaterThanOrEqualTo(64));
          // Nichts liegt darüber: ein Tipp in die Mitte trifft die Taste.
          final targets = {
            for (final e in t.hitTestOnBinding(r.center).path) e.target,
          };
          final ours = t.renderObjectList(
            find.descendant(
              of: _key('hh-place'),
              matching: find.byWidgetPredicate((_) => true),
              matchRoot: true,
            ),
          );
          expect(
            ours.any(targets.contains),
            isTrue,
            reason: '"Bestellen" liegt oben',
          );
        }

        placeVisible();
        // Bis ans Ende der Artikel rollen.
        await t.scrollUntilVisible(
          _key('hh-item-extra-39'),
          300,
          scrollable: find.descendant(
            of: _key('hh-menu-grid'),
            matching: find.byType(Scrollable),
          ).first,
        );
        await t.pumpAndSettle();
        placeVisible();
        await t.tap(_key('hh-new-open'));
        await t.pumpAndSettle();
        placeVisible();
        expect(t.takeException(), isNull);
        await endHandheldApp(t, register);
      },
    );
  }
}
