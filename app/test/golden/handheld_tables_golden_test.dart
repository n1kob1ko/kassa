import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/database.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/devices/printer.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/room.dart';
import 'package:kassa/domain/table_access.dart';
import 'package:kassa/remote/remote_providers.dart';
import 'package:material_ui/material_ui.dart';

import '../support/demo_fixtures.dart' as demo;
import '../support/remote_harness.dart';

// Bildvergleich der Anmeldung und der Tische am Handgerät (Stufe 4b-1, Task
// 12), hochkant 360 x 640: PIN hell und in der Pause; Tische hell, dunkel,
// arabisch und mit Schrift 1,3; mit Räumen; mit "Küchenbon fehlt"; "Tisch 5
// gehört Anna.". Neu erzeugen mit
// `flutter test --update-goldens test/golden/handheld_tables_golden_test.dart`.

const _phone = Size(360, 640);

/// Der Abend an der Kassa: Tisch 2 Anna (Kartenzahlung offen), Tisch 3 der
/// Chef mit wartendem 2. Gang, Tisch 5 Anna, Tisch 9 Ben, Theke 1 der Chef.
Future<void> _evening(WidgetTester t, RegisterUnderTest r) async {
  Future<Order> round(
    int n,
    Cart lines, {
    OrderKind kind = OrderKind.table,
    String? who,
  }) => handheldRun(
    t,
    r.placeAtRegister(
      orderId: '${kind.wire}-$n',
      kind: kind,
      number: n,
      roundId: 'runde-${kind.wire}-$n',
      lines: lines,
      staff: switch (who) {
        'Anna' => r.anna,
        'Ben' => r.ben,
        _ => r.chef,
      },
    ),
  );
  final t2 = await round(
    2,
    const Cart.empty().add(demo.cola).add(demo.cola),
    who: 'Anna',
  );
  await round(
    3,
    const Cart.empty().add(demo.cola).nextCourse(1).add(demo.teigtaschen),
  );
  await round(5, const Cart.empty().add(demo.teigtaschen), who: 'Anna');
  await round(9, const Cart.empty().add(demo.cola), who: 'Ben');
  await round(1, const Cart.empty().add(demo.cola), kind: OrderKind.counter);
  await handheldRun(t, r.untilPrinted());
  await handheldRun(
    t,
    (r.db.update(r.db.orderRows)..where((o) => o.id.equals(t2.id))).write(
      const OrderRowsCompanion(lockedByPaymentId: Value('zahlung-1')),
    ),
  );
}

/// Zwei Cola unter "Neu" an Tisch 7 dieses Geräts.
Future<void> _draftAt7(WidgetTester t) async {
  final c = handheldContainer(t);
  final cola = c.read(mirrorProvider)!.catalog.item('cola');
  await handheldRun(
    t,
    c
        .read(handheldDraftsProvider)
        .update('table:7', (cart) => cart.add(cola).add(cola)),
  );
}

Future<void> _arabic(ProviderContainer c) async {
  final settings = c.read(settingsRepositoryProvider);
  await settings.save(
    (await settings.current()).copyWith(language: AppLanguage.ar),
  );
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 10; i++) {
    await handheldTick(t);
  }
  await t.pumpAndSettle();
}

void main() {
  testWidgets('PIN hell', (t) async {
    final register = await startRegister(t);
    await startPairedHandheld(t, register, size: _phone);
    expect(t.takeException(), isNull);
    await expectLater(
      find.byType(KassaApp),
      matchesGoldenFile('goldens/handgeraet_pin_hell.png'),
    );
    await endHandheldApp(t, register);
  });

  testWidgets('PIN in der Pause nach fünf falschen', (t) async {
    final register = await startRegister(t);
    await startPairedHandheld(t, register, size: _phone);
    for (var i = 0; i < 5; i++) {
      await enterHandheldPin(t, '9999');
    }
    await handheldUntil(
      t,
      find.text('Zu viele falsche PINs. Noch 60 Sekunden.'),
    );
    await t.pump(const Duration(milliseconds: 300));
    expect(t.takeException(), isNull);
    await expectLater(
      find.byType(KassaApp),
      matchesGoldenFile('goldens/handgeraet_pin_pause.png'),
    );
    await endHandheldApp(t, register);
  });

  for (final (name, brightness, scale, arabic) in [
    ('hell', Brightness.light, 1.0, false),
    ('dunkel', Brightness.dark, 1.0, false),
    ('arabisch', Brightness.light, 1.0, true),
    ('gross', Brightness.light, 1.3, false),
  ]) {
    testWidgets('Tische ($name)', (t) async {
      final register = await startRegister(t);
      await _evening(t, register);
      await startLoggedInHandheld(
        t,
        register,
        size: _phone,
        brightness: brightness,
        textScale: scale,
        prepare: arabic ? _arabic : null,
      );
      await _draftAt7(t);
      await _settle(t);
      expect(t.takeException(), isNull);
      await expectLater(
        find.byType(KassaApp),
        matchesGoldenFile('goldens/handgeraet_tische_$name.png'),
      );
      await endHandheldApp(t, register);
    });
  }

  testWidgets('Tische mit Räumen (hell)', (t) async {
    final register = await startRegister(t);
    await t.runAsync(
      () async => register.settings.save(
        (await register.settings.current()).copyWith(
          rooms: const [
            Room(key: 'lokal', first: 1, count: 6),
            Room(key: 'gastgarten', first: 7, count: 6),
            Room(key: 'terrasse', first: 13, count: 4),
          ],
        ),
      ),
    );
    await _evening(t, register);
    await startLoggedInHandheld(t, register, size: _phone);
    await _settle(t);
    expect(t.takeException(), isNull);
    await expectLater(
      find.byType(KassaApp),
      matchesGoldenFile('goldens/handgeraet_tische_raeume.png'),
    );
    await endHandheldApp(t, register);
  });

  testWidgets('Tische mit "Küchenbon fehlt" (hell)', (t) async {
    final register = await startRegister(t);
    await _evening(t, register);
    register.printer.next = const PrintOutcome.failed(PrintProblem.timeout);
    await handheldRun(
      t,
      register.placeAtRegister(
        orderId: 'tisch-4',
        kind: OrderKind.table,
        number: 4,
        roundId: 'runde-4',
        lines: const Cart.empty().add(demo.teigtaschen),
        staff: register.anna,
      ),
    );
    await handheldRun(t, register.untilPrinted());
    await startLoggedInHandheld(t, register, size: _phone);
    await handheldUntil(t, find.byKey(const Key('hh-slip-missing')));
    await _settle(t);
    expect(t.takeException(), isNull);
    await expectLater(
      find.byType(KassaApp),
      matchesGoldenFile('goldens/handgeraet_tische_kuechenbon.png'),
    );
    await endHandheldApp(t, register);
  });

  testWidgets('"Tisch 5 gehört Anna." (hell)', (t) async {
    final register = await startRegister(t);
    await t.runAsync(
      () async => register.settings.save(
        (await register.settings.current()).copyWith(
          tableAccess: TableAccess.own,
        ),
      ),
    );
    await _evening(t, register);
    await startLoggedInHandheld(t, register, size: _phone, pin: benPin);
    await _settle(t);
    await t.tap(find.byKey(const Key('hh-table-5')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Tisch 5 gehört Anna.'), findsOneWidget);
    expect(t.takeException(), isNull);
    await expectLater(
      find.byType(KassaApp),
      matchesGoldenFile('goldens/handgeraet_tische_gehoert_anna.png'),
    );
    await t.pump(const Duration(seconds: 3));
    await endHandheldApp(t, register);
  });
}
