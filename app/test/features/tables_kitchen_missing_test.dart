// Schlussprüfung Stufe 2, I1: Ein Zettel für die Küche, der fehlt, bleibt
// sichtbar, auch wenn seine Bestellung schon zu Ende ist (bezahlt oder ganz
// storniert). Die Übersicht "Tische" zeigt ihn dann oben, mit "Drucken" und
// "Ausblenden"; im Imbiss steht er über dem Bon. Nichts druckt von selbst.

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/kitchen_slip_repository.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/devices/printer.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/kitchen_ticket.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/features/kassa/kassa_screen.dart';
import 'package:kassa/features/kassa/kitchen_service.dart';
import 'package:kassa/features/orders/tables_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../support/cash_pump.dart' show setUpPrinter;
import '../support/demo_fixtures.dart';
import '../support/fake_devices.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart';

/// Eine falsche Küche, die sich jeden Zettel merkt.
class _Kitchen extends FakeKitchenService {
  final tickets = <KitchenTicket>[];

  @override
  Future<PrintOutcome> printTicket(
    KitchenTicket ticket,
    RegisterSettings settings,
  ) {
    tickets.add(ticket);
    return super.printTicket(ticket, settings);
  }
}

/// Restaurant mit 12 Tischen, Drucker eingerichtet, Küchenbon am
/// Bondrucker; Getränke gehen nicht in die Küche.
Future<_Kitchen> _pump(
  WidgetTester t, {
  Size size = const Size(1280, 800),
}) async {
  final k = _Kitchen();
  await pumpRestaurant(
    t,
    size: size,
    extra: [kitchenServiceProvider.overrideWithValue(k)],
  );
  await setUpPrinter(t);
  await setSettings(
    t,
    (s) => s.copyWith(
      kitchenMode: KitchenMode.receiptPrinter,
      kitchenSkipCategories: {cola.categoryId},
    ),
  );
  return k;
}

Finder _key(String key) => find.byKey(Key(key));

Finder _in(Finder of, String text) =>
    find.descendant(of: of, matching: find.text(text));

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.pumpAndSettle();
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

Future<List<KitchenSlip>> _slips(WidgetTester t, String orderId) =>
    containerOf(t).read(kitchenSlipRepositoryProvider).forOrder(orderId);

/// Setzt jeden Zettel von [orderId] auf [state].
Future<void> _allSlips(
  WidgetTester t,
  String orderId,
  KitchenSlipState state,
) async {
  final repo = containerOf(t).read(kitchenSlipRepositoryProvider);
  for (final s in await _slips(t, orderId)) {
    await repo.setState(s.id, state);
  }
  await t.pumpAndSettle();
}

/// Eine Bestellung an Tisch [number] (Teigtaschen, Kennung [id]), deren
/// Rundenzettel gedruckt ist; dann "Alles Offene stornieren" mit Küche an.
/// Der Zettel "STORNO" wartet (der Druck kam nie zu Ende): die Bestellung
/// ist zu Ende, der Zettel fehlt.
Future<void> _cancelledWithMissingSlip(
  WidgetTester t,
  String id,
  int number,
) async {
  final orders = ordersOf(t);
  final anna = await staffOf(t);
  await orders.placeRound(
    orderId: id,
    kind: OrderKind.table,
    number: number,
    roundId: '$id-r1',
    lines: const Cart.empty().add(teigtaschen),
    staff: anna,
    kitchenOn: true,
    kitchenSkipCategories: {cola.categoryId},
  );
  await _allSlips(t, id, KitchenSlipState.printed);
  final done = await orders.cancelAllOpen(
    id,
    reason: CancelReason.notPaid,
    staff: anna,
    kitchenOn: true,
  );
  expect(done.order.state, OrderState.closed);
  expect(done.slip!.state, KitchenSlipState.pending);
  await t.pumpAndSettle();
}

const _theke1 =
    'Ein Küchenbon für Theke 1 ist nicht gedruckt. Bitte in der Küche '
    'nachsehen.';
const _tisch2 =
    'Ein Küchenbon für Tisch 2 ist nicht gedruckt. Bitte in der Küche '
    'nachsehen.';

void main() {
  testWidgets('Theke 1: Küchendrucker aus, gleich bezahlt: die Übersicht '
      'zeigt oben "Küchenbon fehlt" für Theke 1; "Drucken" druckt genau '
      'einmal, der Hinweis geht', (t) async {
    final kitchen = await _pump(t);
    kitchen.next = const PrintOutcome.failed(PrintProblem.unreachable);
    await _tap(t, 'new-counter-order');
    await tapItem(t, 'teigtaschen');
    await t.pumpAndSettle();
    await _tap(t, 'place-order');
    expect(kitchen.tickets, hasLength(1));

    // Solange die Bestellung offen ist: nur an der Kachel, nicht oben.
    expect(_in(_key('counter-tile-1'), 'Küchenbon fehlt'), findsOneWidget);
    expect(_key('kitchen-missing'), findsNothing);

    // "Theke 1" öffnen, "Zahlen" (ein Stück: gleich die Zahl-Ansicht),
    // "Bar", "Fertig".
    await _tap(t, 'counter-tile-1');
    await _tap(t, 'pay-order');
    await _tap(t, 'pay-cash');
    await _tap(t, 'finish-sale');
    await _tap(t, 'order-done');
    expect(_key('tables-screen'), findsOneWidget);
    expect(_key('counter-tile-1'), findsNothing);
    final orderId = await _onlyOrderId(t);
    expect((await ordersOf(t).find(orderId))!.state, OrderState.closed);

    // Der Hinweis steht oben, über den Kacheln, und druckt nicht von selbst.
    expect(_key('kitchen-missing'), findsOneWidget);
    expect(_in(_key('kitchen-missing'), _theke1), findsOneWidget);
    expect(
      t.getRect(_key('kitchen-missing')).bottom,
      lessThanOrEqualTo(t.getRect(_key('table-tile-1')).top),
    );
    expect(
      t.getRect(_key('kitchen-missing')).top,
      greaterThanOrEqualTo(t.getRect(_key('instant-sale')).bottom),
    );
    for (final k in ['kitchen-missing-print', 'kitchen-missing-hide']) {
      expect(t.getSize(_key(k)).height, greaterThanOrEqualTo(48), reason: k);
    }
    await t.pumpAndSettle();
    expect(kitchen.tickets, hasLength(1));

    kitchen.next = const PrintOutcome.ok();
    await _tap(t, 'kitchen-missing-print');
    expect(kitchen.tickets, hasLength(2));
    expect(kitchen.tickets.last.lines.single.name, 'Teigtaschen');
    expect(_key('kitchen-missing'), findsNothing);
    expect(
      [for (final s in await _slips(t, orderId)) s.state],
      [KitchenSlipState.printed],
    );
    await t.pumpAndSettle();
    expect(kitchen.tickets, hasLength(2));
    expect(t.takeException(), isNull);
  });

  testWidgets('Tisch 2 ganz storniert, STORNO-Zettel fehlt, am Tisch sitzt '
      'schon eine neue Bestellung: oben "Tisch 2", die Kachel zeigt die neue '
      'ohne Zeichen; "Ausblenden" nimmt den Hinweis weg, ohne zu drucken', (
    t,
  ) async {
    final kitchen = await _pump(t);
    await _cancelledWithMissingSlip(t, 'alt-tisch-2', 2);
    final placed = await ordersOf(t).placeRound(
      orderId: 'neu-tisch-2',
      kind: OrderKind.table,
      number: 2,
      roundId: 'neu-r1',
      lines: const Cart.empty().add(cola),
      staff: await staffOf(t),
      kitchenOn: true,
      kitchenSkipCategories: {cola.categoryId},
    );
    expect(placed.slip, isNull);
    await t.pumpAndSettle();

    expect(_key('kitchen-missing'), findsOneWidget);
    expect(_in(_key('kitchen-missing'), _tisch2), findsOneWidget);
    expect(_in(_key('table-tile-2'), '3,15 €'), findsOneWidget);
    expect(_in(_key('table-tile-2'), 'Küchenbon fehlt'), findsNothing);
    expect(kitchen.tickets, isEmpty);

    await _tap(t, 'kitchen-missing-hide');
    expect(_key('kitchen-missing'), findsNothing);
    expect(kitchen.tickets, isEmpty);
    expect(
      [for (final s in await _slips(t, 'alt-tisch-2')) s.state],
      [KitchenSlipState.printed, KitchenSlipState.hidden],
    );
    // Die neue Bestellung an Tisch 2 ist unberührt.
    expect(_in(_key('table-tile-2'), '3,15 €'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Neustart: der Hinweis einer beendeten Bestellung steht wieder '
      'da, nichts druckt von selbst', (t) async {
    final kitchen = await _pump(t);
    await _cancelledWithMissingSlip(t, 'alt-tisch-2', 2);
    await pumpKassa(t, sameDatabase: true);
    await t.pumpAndSettle();
    expect(_key('tables-screen'), findsOneWidget);
    expect(_in(_key('kitchen-missing'), _tisch2), findsOneWidget);
    expect(kitchen.tickets, isEmpty);
    expect(kitchen.calls, isEmpty);
  });

  testWidgets('1024 x 600, drei Hinweise: die Übersicht rollt, jede Kachel '
      'und jede Taste lässt sich erreichen', (t) async {
    final kitchen = await _pump(t, size: const Size(1024, 600));
    for (final n in [2, 3, 4]) {
      await _cancelledWithMissingSlip(t, 'alt-tisch-$n', n);
    }
    expect(_key('kitchen-missing'), findsNWidgets(3));
    for (final n in [2, 3, 4]) {
      expect(
        find.text(
          'Ein Küchenbon für Tisch $n ist nicht gedruckt. Bitte in der Küche '
          'nachsehen.',
        ),
        findsOneWidget,
      );
    }
    // Die zwei Tasten oben bleiben im Bild.
    for (final k in ['instant-sale', 'new-counter-order']) {
      expect(_key(k).hitTestable(), findsOneWidget, reason: k);
    }
    // Tisch 12 liegt unter den Hinweisen; rollen bringt ihn ins Bild.
    final scroll = find
        .descendant(
          of: find.byType(TablesScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    await t.scrollUntilVisible(_key('table-tile-12'), 80, scrollable: scroll);
    await t.pumpAndSettle();
    expect(_key('table-tile-12').hitTestable(), findsOneWidget);
    await t.tap(_key('table-tile-12'));
    await t.pumpAndSettle();
    expect(textOf(t, const Key('order-header')), 'Tisch 12');
    expect(kitchen.tickets, isEmpty);
    _expectNoOverflow(t);
  });

  testWidgets('Imbiss: der Hinweis einer beendeten Bestellung steht über dem '
      'Bon; "Drucken" druckt einmal; ohne solchen Zettel kein Hinweis', (
    t,
  ) async {
    final kitchen = await _pump(t);
    await _cancelledWithMissingSlip(t, 'alt-tisch-2', 2);
    await setSettings(t, (s) => s.copyWith(registerKind: RegisterKind.imbiss));
    expect(find.byType(KassaScreen), findsOneWidget);
    expect(_key('tables-screen'), findsNothing);
    expect(_in(_key('kitchen-missing'), _tisch2), findsOneWidget);
    // Der Hinweis steht über dem Kopf des Bons.
    expect(
      t.getRect(_key('kitchen-missing')).bottom,
      lessThanOrEqualTo(t.getRect(find.byKey(const Key('cart-total'))).top),
    );
    expect(kitchen.tickets, isEmpty);

    await _tap(t, 'kitchen-missing-print');
    expect(kitchen.tickets, hasLength(1));
    expect(kitchen.tickets.single.lines.single.name, 'Teigtaschen');
    expect(_key('kitchen-missing'), findsNothing);
    await t.pumpAndSettle();
    expect(kitchen.tickets, hasLength(1));
    expect(t.takeException(), isNull);
  });
}

/// Die Kennung der einzigen Bestellung in der Datenbank.
Future<String> _onlyOrderId(WidgetTester t) async {
  final rows = await containerOf(t)
      .read(databaseProvider)
      .customSelect('SELECT id FROM orders')
      .get();
  expect(rows, hasLength(1));
  return rows.single.read<String>('id');
}

/// Kein Fehler, kein Text ragt aus seinem Rahmen.
void _expectNoOverflow(WidgetTester t) {
  expect(t.takeException(), isNull);
  for (final e in find.byType(RichText).evaluate()) {
    final box = e.renderObject;
    if (box is! RenderParagraph || !box.attached || !box.hasSize) continue;
    if (box.overflow == TextOverflow.ellipsis) continue;
    expect(
      box.didExceedMaxLines,
      isFalse,
      reason: '"${box.text.toPlainText()}" ist abgeschnitten',
    );
  }
}
