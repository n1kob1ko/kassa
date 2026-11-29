// Der Verkauf im Imbiss mit weiteren Stationen (Stufe 3a, Task 6): je Station
// ein Küchenbon, Hinweise mit dem Namen der Station.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/devices/printer.dart';
import 'package:kassa/domain/kitchen_ticket.dart';
import 'package:material_ui/material_ui.dart';

import '../support/demo_fixtures.dart';
import '../support/kassa_pump.dart';
import '../support/pump.dart';
import '../support/sales.dart';
import '../support/station_rig.dart';

Finder _key(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester t, String key) async {
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

/// Huhn Bowl XXL mit Nudeln über das Zusammenstellen.
Future<void> _bowl(WidgetTester t) async {
  await tapItem(t, 'huhn-bowl');
  await t.pumpAndSettle();
  await t.tap(_key('opt-${xxl.id}'));
  await t.pump();
  await t.tap(_key('opt-${nudeln.id}'));
  await t.pump();
  await _tap(t, 'add-to-cart');
}

/// Startet die Kassa mit [rig] und stellt sie darauf ein.
Future<void> _pump(WidgetTester t, StationRig rig) async {
  await pumpKassa(
    t,
    overrides: [
      ...await memoryOverrides(printer: rig.receipt),
      ...rig.overrides,
    ],
  );
  await setSettings(t, rig.settings);
}

/// Cola und Bowl bar bezahlt, bis "Verkauf fertig".
Future<void> _sell(WidgetTester t, {bool cola = true, bool bowl = true}) async {
  if (cola) await tapItem(t, 'cola');
  if (bowl) await _bowl(t);
  await _tap(t, 'pay-cash');
  await _tap(t, 'finish-sale');
  await t.pumpAndSettle();
}

Finder _text(String text) => find.text(text);

void main() {
  testWidgets('Imbiss mit Bar am eigenen Drucker: Cola + Bowl bar bezahlt → '
      'Bon, Küchenbon mit Bowl, Zettel BAR mit Cola', (t) async {
    final rig = StationRig();
    await _pump(t, rig);
    await _sell(t);
    expect(rig.receipt.printed, hasLength(1));
    expect(rig.kitchen.rasters, hasLength(1));
    expect(rig.bar.rasters, hasLength(1));
    expect(rig.titles.toSet(), {'KÜCHE', 'BAR'});
    expect(rig.linesOf('KÜCHE'), ['Huhn Bowl']);
    expect(rig.linesOf('BAR'), ['Cola 0,33 l']);
    // Beide Zettel sind gedruckt: kein Hinweis.
    expect(_key('kitchen-state'), findsNothing);
    expect(_key('late-kitchen'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Bar am Bondrucker: Reihenfolge am Bondrucker ist Bon, dann '
      'Zettel der Bar, dann der Bon des nächsten Verkaufs', (t) async {
    final rig = StationRig(
      mode: KitchenMode.receiptPrinter,
      barAtReceipt: true,
    );
    await _pump(t, rig);
    await _sell(t);
    await _tap(t, 'next-customer');
    await _sell(t);
    // Bon, Küchenbon der Küche, Zettel der Bar; dann der nächste Bon.
    expect(
      [for (final e in rig.receipt.printedJobs) e.kind],
      ['receipt', 'raster', 'raster', 'receipt', 'raster', 'raster'],
    );
    expect(rig.titles, ['KÜCHE', 'BAR', 'KÜCHE', 'BAR']);
    expect(rig.kitchen.rasters, isEmpty);
    expect(rig.bar.rasters, isEmpty);
  });

  testWidgets('Küche aus, Bar da: nur der Zettel der Bar; nur Bowl im Bon: '
      'kein Zettel', (t) async {
    final rig = StationRig(mode: KitchenMode.off);
    await _pump(t, rig);
    await _sell(t);
    expect(rig.titles, ['BAR']);
    expect(rig.kitchen.rasters, isEmpty);
    expect(rig.bar.rasters, hasLength(1));
    expect(_key('kitchen-state'), findsNothing);
    await _tap(t, 'next-customer');
    await _sell(t, cola: false);
    expect(rig.titles, ['BAR'], reason: 'für die Bowl allein kein Zettel');
    expect(rig.bar.rasters, hasLength(1));
    expect(rig.kitchen.rasters, isEmpty);
    expect(_key('kitchen-state'), findsNothing);
    expect(_key('late-kitchen'), findsNothing);
  });

  testWidgets('Drucker der Bar fällt aus, "Nächster Kunde": Hinweis '
      '"Küchenbon nicht gedruckt: Bar"; "Küchenbon drucken" druckt nur an '
      'der Bar', (t) async {
    final rig = StationRig();
    await _pump(t, rig);
    final hold = rig.bar.hold = Completer<void>();
    await _sell(t);
    // Die Bar druckt noch: "Verkauf fertig" wartet nicht darauf.
    expect(_key('next-customer'), findsOneWidget);
    expect(_key('kitchen-state'), findsNothing);
    await _tap(t, 'next-customer');
    rig.bar
      ..next = const PrintOutcome.failed(PrintProblem.paperOut)
      ..hold = null;
    hold.complete();
    await t.pumpAndSettle();
    final late = find.byKey(const Key('late-kitchen'));
    expect(
      find.descendant(
        of: late,
        matching: _text('Küchenbon nicht gedruckt: Bar'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: late,
        matching: _text('Drucker nicht bereit. Das Papier ist leer.'),
      ),
      findsOneWidget,
    );
    final before = (rig.kitchen.rasters.length, rig.bar.rasters.length);

    rig.bar.next = const PrintOutcome.ok();
    await _tap(t, 'late-kitchen-reprint');
    // Nur die Bar druckt noch einmal, die Küche nicht.
    expect(rig.kitchen.rasters, hasLength(before.$1));
    expect(rig.bar.rasters, hasLength(before.$2 + 1));
    expect(late, findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Küche und Bar scheitern, "Verkauf fertig": beide stehen im '
      'Hinweis, "Küchenbon drucken" druckt beide', (t) async {
    final rig = StationRig();
    await _pump(t, rig);
    rig.kitchen.next = const PrintOutcome.failed(PrintProblem.paperOut);
    rig.bar.next = const PrintOutcome.failed(PrintProblem.paperOut);
    await _sell(t);
    final box = find.byKey(const Key('kitchen-state'));
    expect(
      find.descendant(
        of: box,
        matching: _text('Küchenbon nicht gedruckt: Bar, Küche'),
      ),
      findsOneWidget,
    );
    rig.kitchen.next = const PrintOutcome.ok();
    rig.bar.next = const PrintOutcome.ok();
    await _tap(t, 'kitchen-reprint');
    expect(rig.kitchen.rasters, hasLength(2));
    expect(rig.bar.rasters, hasLength(2));
    expect(_text('Küchenbon gedruckt.'), findsOneWidget);
  });

  testWidgets('Bon-Detail "Küchenbon drucken": Kopie an beiden Stationen', (
    t,
  ) async {
    final rig = StationRig();
    await _pump(t, rig);
    await _sell(t);
    await _tap(t, 'next-customer');
    final before = rig.rendered.length;
    await _tap(t, 'tab-Bons');
    await _tap(t, 'receipt-1');
    await _tap(t, 'print-kitchen');
    final copies = rig.rendered.skip(before).toList();
    expect([for (final c in copies) c.title]..sort(), ['BAR', 'KÜCHE']);
    expect({for (final c in copies) c.kind}, {KitchenTicketKind.copy});
    expect(rig.kitchen.rasters, hasLength(2));
    expect(rig.bar.rasters, hasLength(2));
    expect(t.takeException(), isNull);
  });

  testWidgets('bestätigte unklare Kartenzahlung: Zettel je Station', (t) async {
    final rig = StationRig();
    final overrides = [
      ...await memoryOverrides(printer: rig.receipt),
      ...rig.overrides,
    ];
    final c = ProviderContainer(overrides: overrides);
    try {
      final staff = await c.read(staffRepositoryProvider).all();
      final anna = staff.firstWhere((s) => s.name == 'Anna');
      final repo = c.read(settingsRepositoryProvider);
      await repo.save(rig.settings(await repo.current()));
      final payments = c.read(cardPaymentRepositoryProvider);
      await payments.begin(paymentId: 'p1', cart: cart, staff: anna);
      await payments.markUnknown('p1');
    } finally {
      c.dispose();
    }
    await pumpKassa(t, overrides: overrides);
    await t.pumpAndSettle();
    await _tap(t, 'unclear-paid');
    await _tap(t, 'unclear-confirm');
    expect(rig.kitchen.rasters, hasLength(1));
    expect(rig.bar.rasters, hasLength(1));
    expect(rig.linesOf('KÜCHE'), ['Huhn Bowl']);
    expect(rig.linesOf('BAR'), ['Cola 0,33 l']);
    expect(t.takeException(), isNull);
  });

  testWidgets('Storno im Bon-Detail: der Kasten nennt die Station, deren '
      'STORNO-Zettel fehlt; "Küchenbon drucken" druckt nur dort', (t) async {
    final rig = StationRig();
    await _pump(t, rig);
    await _sell(t);
    await _tap(t, 'next-customer');
    await _tap(t, 'tab-Bons');
    await _tap(t, 'receipt-1');
    rig.bar.next = const PrintOutcome.failed(PrintProblem.paperOut);
    await _tap(t, 'void-receipt');
    await _tap(t, 'confirm-void');
    final box = find.byKey(const Key('void-kitchen'));
    expect(
      find.descendant(
        of: box,
        matching: _text('Küchenbon nicht gedruckt: Bar'),
      ),
      findsOneWidget,
    );
    final before = (rig.kitchen.rasters.length, rig.bar.rasters.length);
    rig.bar.next = const PrintOutcome.ok();
    await _tap(t, 'void-kitchen-reprint');
    expect(rig.kitchen.rasters, hasLength(before.$1));
    expect(rig.bar.rasters, hasLength(before.$2 + 1));
    expect(_text('Küchenbon gedruckt.'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Küche scheitert zuerst, "Küchenbon drucken" läuft, dann '
      'scheitert die Bar: kein zweiter Druck der Küche, die Bar geht nicht '
      'verloren', (t) async {
    final rig = StationRig();
    await _pump(t, rig);
    rig.kitchen.next = const PrintOutcome.failed(PrintProblem.paperOut);
    final barHold = rig.bar.hold = Completer<void>();
    await _sell(t);
    await _tap(t, 'next-customer');
    final late = find.byKey(const Key('late-kitchen'));
    expect(
      find.descendant(
        of: late,
        matching: _text('Küchenbon nicht gedruckt: Küche'),
      ),
      findsOneWidget,
    );
    expect(rig.kitchen.rasters, hasLength(1));

    // "Küchenbon drucken" läuft (der Drucker hängt noch) ...
    final kitchenHold = rig.kitchen.hold = Completer<void>();
    rig.kitchen.next = const PrintOutcome.ok();
    await t.tap(_key('late-kitchen-reprint'));
    await t.pump();
    // ... da scheitert die Bar.
    rig.bar
      ..next = const PrintOutcome.failed(PrintProblem.paperOut)
      ..hold = null;
    barHold.complete();
    await t.pump();
    await t.pump();
    // Ein zweiter Tipp druckt die Küche nicht noch einmal.
    await t.tap(_key('late-kitchen-reprint'), warnIfMissed: false);
    await t.pump();
    kitchenHold.complete();
    rig.kitchen.hold = null;
    await t.pumpAndSettle();
    expect(rig.kitchen.rasters, hasLength(2), reason: 'einmal nachgedruckt');
    // Die Küche ist gedruckt, die Bar fehlt weiter und steht im Hinweis.
    expect(late, findsOneWidget);
    expect(
      find.descendant(
        of: late,
        matching: _text('Küchenbon nicht gedruckt: Bar'),
      ),
      findsOneWidget,
    );
    expect(rig.bar.rasters, hasLength(1), reason: 'nichts von selbst');
  });

  testWidgets('Bar scheitert, die Küche hat noch kein Ergebnis: "Küchenbon '
      'drucken" druckt die Bar; scheitert die Küche später, steht sie nach '
      '"Nächster Kunde" im Hinweis', (t) async {
    final rig = StationRig();
    await _pump(t, rig);
    final kitchenHold = rig.kitchen.hold = Completer<void>();
    rig.bar.next = const PrintOutcome.failed(PrintProblem.paperOut);
    await _sell(t);
    expect(
      find.descendant(
        of: _key('kitchen-state'),
        matching: _text('Küchenbon nicht gedruckt: Bar'),
      ),
      findsOneWidget,
    );
    rig.bar.next = const PrintOutcome.ok();
    await _tap(t, 'kitchen-reprint');
    expect(rig.bar.rasters, hasLength(2));
    await _tap(t, 'next-customer');
    expect(_key('late-kitchen'), findsNothing);

    rig.kitchen
      ..next = const PrintOutcome.failed(PrintProblem.paperOut)
      ..hold = null;
    kitchenHold.complete();
    await t.pumpAndSettle();
    expect(
      find.descendant(
        of: _key('late-kitchen'),
        matching: _text('Küchenbon nicht gedruckt: Küche'),
      ),
      findsOneWidget,
    );
    expect(rig.kitchen.rasters, hasLength(1), reason: 'nichts von selbst');
  });
}
