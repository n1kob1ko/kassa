// Stufe 4a, Task 11 (Spec 5): Abstürze bei Übergabe und Abmelden. Die
// Datenbank bleibt, die App (ProviderContainer, Widgets) wird neu aufgebaut,
// wie in `order_crash_test.dart`.
//
// - Die Übergabe schreibt in einer Transaktion (Besitzer und Eintrag). Stürzt
//   die Kassa nach dem Schreiben ab, bevor die Meldung steht (die Antwort
//   kommt nie an), gehört der Tisch nach dem Neustart der neuen Person.
// - Mitten in der Transaktion: ein Trigger nur für diesen Test bricht vor dem
//   Eintrag ab; danach gehört der Tisch noch der alten Person.
// - Nach dem Kassieren, vor dem Abmelden: Die Anmeldung steht nie in der
//   Datenbank; nach dem Neustart fragt die Kassa nach der PIN, wie immer.

import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/order_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/staff.dart';
import 'package:kassa/domain/table_access.dart';
import 'package:kassa/features/login/pin_screen.dart';
import 'package:kassa/features/login/session.dart';
import 'package:material_ui/material_ui.dart';

import '../data/order_payment_test.dart' show statesOf;
import '../support/cash_pump.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';

Finder _key(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.pumpAndSettle();
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

/// Eine Ablage, deren Übergabe schreibt und dann hängt: die Antwort kommt nie
/// an, die Meldung steht nie da (der Absturz danach).
class _HangsAfterHandOver extends OrderRepository {
  _HangsAfterHandOver(super.db, super.clock, super.days);

  @override
  Future<Order> handOver(
    String orderId, {
    required Staff to,
    required Staff by,
  }) async {
    await super.handOver(orderId, to: to, by: by);
    return Completer<Order>().future;
  }
}

/// Datenbank im Speicher mit Uhr am Abend, Restaurant mit zwölf Tischen.
Future<List<Override>> _base({
  TableAccess access = TableAccess.all,
  bool logout = false,
}) async {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final base = await memoryOverrides(
    clock: FixedClock(DateTime(2026, 11, 17, 18, 42)),
  );
  final c = ProviderContainer(overrides: base);
  try {
    final settings = c.read(settingsRepositoryProvider);
    await settings.save(
      (await settings.current()).copyWith(
        registerKind: RegisterKind.restaurant,
        tableCount: 12,
        tableAccess: access,
        logoutAfterOrder: logout,
      ),
    );
  } finally {
    c.dispose();
  }
  return base;
}

/// Der ganze Inhalt jeder Tabelle, Zeile für Zeile.
Future<Map<String, List<Map<String, Object?>>>> _snapshotAll(
  KassaDatabase db,
) async {
  final names = [
    for (final r
        in await db
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table' "
              "AND name NOT LIKE 'sqlite_%' ORDER BY name",
            )
            .get())
      r.read<String>('name'),
  ];
  return {
    for (final t in names)
      t: [
        for (final r
            in await db.customSelect('SELECT * FROM "$t" ORDER BY rowid').get())
          r.data,
      ],
  };
}

/// Das Protokoll ohne Lücke: die Nummern laufen von 1 ohne Sprung.
void _expectNoGap(List<OrderEvent> events) {
  expect(events.map((e) => e.seq), [
    for (var i = 1; i <= events.length; i++) i,
  ]);
}

void main() {
  testWidgets('Absturz zwischen handOver und der Meldung: nach dem Neustart '
      'gehört der Tisch der neuen Person, das Protokoll ist lückenlos', (
    t,
  ) async {
    final base = await _base(access: TableAccess.own);
    // Erster Lauf: der Chef übergibt Tisch 5 an Anna; die Antwort kommt nie.
    await pumpKassa(
      t,
      pin: '4711',
      overrides: [
        ...base,
        orderRepositoryProvider.overrideWith(
          (ref) => _HangsAfterHandOver(
            ref.watch(databaseProvider),
            ref.watch(clockProvider),
            ref.watch(dayRepositoryProvider),
          ),
        ),
      ],
    );
    final chef = await staffOf(t, '4711');
    final anna = await staffOf(t);
    await tisch5(ordersOf(t), staff: chef);
    await t.pumpAndSettle();
    await _tap(t, 'table-tile-5');
    await _tap(t, 'order-more');
    await _tap(t, 'order-more-hand-over');
    await _tap(t, 'hand-over-to-${anna.id}');
    // Geschrieben, aber keine Meldung.
    expect(_key('hand-over-toast'), findsNothing);
    expect((await ordersOf(t).find(tisch5Id))!.ownerId, anna.id);

    // Neustart: Anna meldet sich an.
    await pumpKassa(t, overrides: base);
    await t.pumpAndSettle();
    expect(_key('tables-screen'), findsOneWidget);
    expect(_key('hand-over-toast'), findsNothing);
    final order = (await ordersOf(t).find(tisch5Id))!;
    expect((order.ownerId, order.ownerName), (anna.id, 'Anna'));
    final events = await ordersOf(t).events(tisch5Id);
    _expectNoGap(events);
    final handed = events.where((e) => e.kind == OrderEventKind.handedOver);
    expect(handed, hasLength(1));
    expect(handed.single.staffName, 'Chef');
    expect(handed.single.details, {
      'fromId': chef.id,
      'fromName': 'Chef',
      'toId': anna.id,
      'toName': 'Anna',
    });
    final (db, replay) = await statesOf(ordersOf(t), tisch5Id);
    expect(replay, db);

    // Der Tisch ist Annas: sie öffnet ihn ohne Hinweis.
    await _tap(t, 'table-tile-5');
    expect(_key('tables-not-yours'), findsNothing);
    expect(find.byKey(const ValueKey('order-$tisch5Id')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Absturz mitten in der Übergabe (vor dem Eintrag): nach dem '
      'Neustart gehört der Tisch noch dem Chef, nichts ist halb', (t) async {
    final base = await _base();
    await pumpKassa(t, pin: '4711', overrides: base);
    final chef = await staffOf(t, '4711');
    final anna = await staffOf(t);
    await tisch5(ordersOf(t), staff: chef);
    final db = containerOf(t).read(databaseProvider);
    final before = await _snapshotAll(db);
    await db.customStatement(
      'CREATE TEMP TRIGGER absturz '
      "BEFORE INSERT ON order_events WHEN NEW.kind = 'handed_over' BEGIN "
      "SELECT RAISE(ABORT, 'Absturz'); END",
    );
    await expectLater(
      ordersOf(t).handOver(tisch5Id, to: anna, by: chef),
      throwsA(
        predicate((Object e) => e.toString().contains('Absturz'), 'Absturz'),
      ),
    );
    await db.customStatement('DROP TRIGGER IF EXISTS temp.absturz');

    await pumpKassa(t, overrides: base);
    await t.pumpAndSettle();
    expect(await _snapshotAll(db), before);
    final order = (await ordersOf(t).find(tisch5Id))!;
    expect(order.ownerId, chef.id);
    final events = await ordersOf(t).events(tisch5Id);
    _expectNoGap(events);
    expect(events.where((e) => e.kind == OrderEventKind.handedOver), isEmpty);

    // Noch einmal: alles.
    final done = await ordersOf(t).handOver(tisch5Id, to: anna, by: chef);
    expect(done.ownerId, anna.id);
    _expectNoGap(await ordersOf(t).events(tisch5Id));
  });

  testWidgets('Absturz nach dem Kassieren vor dem Abmelden: nach dem Neustart '
      'fragt die Kassa nach der PIN (wie immer), nichts ist doppelt', (
    t,
  ) async {
    final base = await _base(logout: true);
    await pumpKassa(t, overrides: base);
    final anna = await staffOf(t);
    await tisch5(ordersOf(t), staff: anna);
    await t.pumpAndSettle();
    await _tap(t, 'table-tile-5');
    await _tap(t, 'pay-order');
    await _tap(t, 'pay-all');
    await _tap(t, 'pay-cash');
    await _tap(t, 'given-3000');
    await _tap(t, 'finish-sale');
    // Bezahlt, das Rückgeld steht da: noch angemeldet, "Fertig" ungetippt.
    expect(_key('change-done'), findsOneWidget);
    expect(containerOf(t).read(sessionProvider), isNotNull);
    expect(find.byType(PinScreen), findsNothing);
    final db = containerOf(t).read(databaseProvider);
    final before = await _snapshotAll(db);
    expect(before['receipts'], hasLength(1));
    expect((await ordersOf(t).find(tisch5Id))!.state, OrderState.closed);

    // Absturz; die Kassa kommt neu herauf: die PIN-Eingabe steht, die
    // Kassa liest nur.
    await t.pumpWidget(const SizedBox());
    await pumpApp(t, const KassaApp(), overrides: base);
    await t.pumpAndSettle();
    expect(find.byType(PinScreen), findsOneWidget);
    expect(containerOf(t).read(sessionProvider), isNull);
    expect(await _snapshotAll(db), before);

    await typePin(t, '1234');
    await t.pumpAndSettle();
    expect(_key('tables-screen'), findsOneWidget);
    expect(await receiptCount(t), 1);
    expect(await _snapshotAll(db), before);
    final (stored, replay) = await statesOf(ordersOf(t), tisch5Id);
    expect(replay, stored);
    final paid = (await ordersOf(t).events(tisch5Id))
        .where((e) => e.kind == OrderEventKind.paid)
        .toList();
    expect(paid, hasLength(1));
    expect(t.takeException(), isNull);
  });
}
