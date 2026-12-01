// Stufe 4b-2a, Fixwelle (Spec 5.3, 11.10 Punkte 46 und 47): An der Kassa
// steht über den Tischen eine Zeile für jeden Bon vom Handgerät ohne Beleg,
// mit "Drucken", wie "Küchenbon fehlt". Sie kommt aus der Datenbank, steht
// also auch nach einem Neustart; nichts druckt von selbst. Ohne Handgerät
// und ohne Bondrucker steht nichts da.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart' show RegisterKind;
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/devices/printer.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/receipt.dart';
import 'package:kassa/remote/command.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/cash_pump.dart' show queryRows;
import '../../support/demo_fixtures.dart';
import '../../support/fake_devices.dart';
import '../../support/kassa_pump.dart';
import '../../support/orders.dart';
import '../../support/pump.dart';

/// Ein Bon für Tisch [table], bar bezahlt; mit [handheld] dazu die gemerkte
/// Antwort `ok` auf `payCash` des Handgeräts `h1` (wie CommandRunner sie
/// schreibt).
Future<Receipt> seedReceipt(
  WidgetTester t,
  int table, {
  bool handheld = true,
}) async {
  final c = containerOf(t);
  final anna = await staffOf(t);
  final placed = await c
      .read(orderRepositoryProvider)
      .placeRound(
        orderId: 'bestellung-$table',
        kind: OrderKind.table,
        number: table,
        roundId: 'runde-$table',
        lines: const Cart.empty().add(cola).add(teigtaschen),
        staff: anna,
        kitchenOn: false,
        kitchenSkipCategories: const {},
      );
  final receipt = await c
      .read(receiptRepositoryProvider)
      .finalizeCashSale(
        saleId: 'bon-tisch-$table',
        cart: billOf(placed.order),
        givenCents: 5000,
        staff: anna,
      );
  if (handheld) {
    await c
        .read(handheldRepositoryProvider)
        .saveAnswer(
          commandId: 'zahlung-$table',
          handheldId: 'h1',
          staffId: anna.id,
          kind: PayCash.wireKind,
          answerJson: jsonEncode(
            RemoteAnswer.ok({
              'receiptId': receipt.id,
              'number': receipt.number,
            }).toJson(),
          ),
        );
  }
  await t.pumpAndSettle();
  return receipt;
}

/// Die Kassa als Restaurant, mit Bondrucker (oder ohne).
Future<FakePrinter> openRegister(
  WidgetTester t, {
  bool printer = true,
  Brightness brightness = Brightness.light,
}) async {
  final fake = FakePrinter();
  await pumpKassa(
    t,
    overrides: await memoryOverrides(printer: fake),
    brightness: brightness,
  );
  await setSettings(
    t,
    (s) => s.copyWith(
      registerKind: RegisterKind.restaurant,
      tableCount: 12,
      printerKind: printer ? PrinterKind.network : PrinterKind.none,
      printerAddress: '192.0.2.50',
    ),
  );
  expect(find.byKey(const Key('tables-screen')), findsOneWidget);
  return fake;
}

void main() {
  testWidgets('ein Bon vom Handgerät ohne Beleg: die Zeile mit Nummer und '
      'Tisch; "Drucken" druckt ihn einmal ohne Lade, hält "gedruckt" fest, '
      'und die Zeile geht', (t) async {
    final printer = await openRegister(t);
    final r = await seedReceipt(t, 5);
    expect(find.byKey(const Key('handheld-receipt-missing')), findsOneWidget);
    expect(
      find.text('Bon ${r.number} für Tisch 5 vom Handgerät ist nicht gedruckt.'),
      findsOneWidget,
    );
    // Nichts druckt von selbst.
    await t.pump(const Duration(seconds: 30));
    await t.pumpAndSettle();
    expect(printer.log, isEmpty);

    printer.next = const PrintOutcome.failed(PrintProblem.paperOut);
    await t.tap(find.byKey(const Key('handheld-receipt-missing-print')));
    await t.pumpAndSettle();
    expect(printer.log, ['print:${r.id}']);
    // Gescheitert: die Zeile bleibt.
    expect(find.byKey(const Key('handheld-receipt-missing')), findsOneWidget);

    printer.next = const PrintOutcome.ok();
    await t.tap(find.byKey(const Key('handheld-receipt-missing-print')));
    await t.pumpAndSettle();
    expect(printer.log, ['print:${r.id}', 'print:${r.id}']);
    expect(printer.drawerOpened, 0);
    expect(find.byKey(const Key('handheld-receipt-missing')), findsNothing);
    expect(
      await queryRows(t, 'SELECT receipt_id, kind FROM receipt_deliveries'),
      [
        {'receipt_id': r.id, 'kind': 'printed'},
      ],
    );
  });

  testWidgets('übersteht einen Neustart; zwei Bons stehen als zwei Zeilen, '
      'der ältere zuerst', (t) async {
    final printer = await openRegister(t);
    final a = await seedReceipt(t, 5);
    final b = await seedReceipt(t, 7);
    await pumpKassa(t, sameDatabase: true);
    await t.pumpAndSettle();
    final rows = find.byKey(const Key('handheld-receipt-missing'));
    expect(rows, findsNWidgets(2));
    expect(
      t.getTopLeft(find.textContaining('Bon ${a.number} ')).dy,
      lessThan(t.getTopLeft(find.textContaining('Bon ${b.number} ')).dy),
    );
    expect(printer.log, isEmpty);
  });

  testWidgets('ohne Handgerät (ein Bon der Kassa ohne Beleg) und ohne '
      'Bondrucker: keine Zeile', (t) async {
    await openRegister(t);
    await seedReceipt(t, 5, handheld: false);
    expect(find.byKey(const Key('handheld-receipt-missing')), findsNothing);

    await openRegister(t, printer: false);
    await seedReceipt(t, 6);
    expect(find.byKey(const Key('handheld-receipt-missing')), findsNothing);
  });
}
