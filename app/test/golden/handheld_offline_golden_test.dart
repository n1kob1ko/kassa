import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/remote/remote_providers.dart';
import 'package:material_ui/material_ui.dart';

import '../support/demo_fixtures.dart' as demo;
import '../support/remote_harness.dart';

// Bildvergleich des Handgeräts ohne Verbindung (Stufe 4b-1, Task 15),
// hochkant 360 x 640: der rote Balken über der Bestellung hell, dunkel und
// arabisch; "im Zweifel"; "Kassa nicht gefunden" mit Schrift 1,3; an der
// Kassa entfernt; eine andere Version. Neu erzeugen (nur neue Bilder) mit
// `flutter test --update-goldens test/golden/handheld_offline_golden_test.dart`.

const _phone = Size(360, 640);

Finder _key(String k) => find.byKey(Key(k));

/// Tisch 5 gehört Anna (an der Kassa bestellt: zwei Cola); die Uhr der
/// Kassa zeigt 19:42.
Future<void> _table5(WidgetTester t, RegisterUnderTest r) async {
  r.clock.value = DateTime(2026, 11, 17, 19, 42);
  await handheldRun(
    t,
    r.placeAtRegister(
      orderId: 'tisch-5',
      kind: OrderKind.table,
      number: 5,
      roundId: 'runde-5',
      lines: const Cart.empty().add(demo.cola).add(demo.cola),
      staff: r.anna,
    ),
  );
  await handheldRun(t, r.untilPrinted());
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

/// Öffnet Tisch 5 und legt zweimal Teigtaschen und einmal Pommes in "Neu".
Future<void> _openWithNew(WidgetTester t) async {
  await t.tap(_key('hh-table-5'));
  await t.pumpAndSettle();
  await t.tap(_key('hh-cat-snacks'));
  await t.pump();
  for (final id in ['teigtaschen', 'teigtaschen', 'pommes']) {
    await t.ensureVisible(_key('hh-item-$id'));
    await t.pumpAndSettle();
    await t.tap(_key('hh-item-$id'));
    await t.pump();
  }
  // Die Karte wieder von oben.
  await t.drag(_key('hh-menu-grid'), const Offset(0, 1000));
  await _settle(t);
}

/// Die Leitung reißt ab, und die Kassa ist nicht erreichbar.
void _drop(RegisterUnderTest r) {
  r.reachable = false;
  final (hand, reg) = r.links.last;
  reg.onSend = (_) => null;
  hand.cut();
}

Future<void> Function(ProviderContainer c) _becomeHandheld(int number) =>
    (c) => c
        .read(settingsRepositoryProvider)
        .becomeHandheld(
          registerName: 'YICHI',
          registerAddress: harnessAddress,
          number: number,
        );

Future<void> _match(WidgetTester t, String name) async {
  expect(t.takeException(), isNull);
  await expectLater(
    find.byType(KassaApp),
    matchesGoldenFile('goldens/handgeraet_offline_$name.png'),
  );
}

void main() {
  for (final (name, brightness, arabic) in [
    ('bestellung_hell', Brightness.light, false),
    ('bestellung_dunkel', Brightness.dark, false),
    ('bestellung_arabisch', Brightness.light, true),
  ]) {
    testWidgets('Balken über der Bestellung ($name)', (t) async {
      final register = await startRegister(t);
      await _table5(t, register);
      await startLoggedInHandheld(
        t,
        register,
        size: _phone,
        brightness: brightness,
        prepare: arabic ? _arabic : null,
      );
      await _openWithNew(t);
      _drop(register);
      await handheldUntil(t, _key('hh-offline-bar'));
      await _settle(t);
      expect(_key('hh-stale-at'), findsOneWidget);
      await _match(t, name);
      await endHandheldApp(t, register);
    });
  }

  testWidgets('im Zweifel', (t) async {
    final register = await startRegister(t);
    await _table5(t, register);
    await startLoggedInHandheld(t, register, size: _phone);
    await _openWithNew(t);
    register.runner.afterRun = (_, _) async => _drop(register);
    await t.tap(_key('hh-place'));
    await handheldUntil(t, _key('hh-offline-bar'));
    await _settle(t);
    expect(
      handheldContainer(t)
          .read(handheldDraftsProvider)
          .drafts
          .value['table:5']!
          .inDoubt,
      isTrue,
    );
    await _match(t, 'zweifel');
    await endHandheldApp(t, register);
  });

  testWidgets('Kassa nicht gefunden (Schrift 1,3)', (t) async {
    final register = await startRegister(t);
    final paired = await pairedIdentity(t, register);
    register.reachable = false;
    await startHandheldApp(
      t,
      register,
      camera: FakeCamera(),
      ids: paired.ids,
      textScale: 1.3,
      prepare: _becomeHandheld(paired.number),
    );
    await handheldUntil(t, _key('hh-not-found'), steps: 260);
    await _settle(t);
    await _match(t, 'nicht_gefunden_gross');
    await endHandheldApp(t, register);
  });

  testWidgets('an der Kassa entfernt', (t) async {
    final register = await startRegister(t);
    await startLoggedInHandheld(t, register, size: _phone);
    final id = await handheldRun(
      t,
      handheldContainer(t).read(identityStoreProvider).read(),
    );
    await handheldRun(t, register.hub.remove(id!.deviceId));
    await handheldUntil(t, _key('hh-removed'));
    await _settle(t);
    await _match(t, 'entfernt');
    await endHandheldApp(t, register);
  });

  testWidgets('andere Version', (t) async {
    final register = await startRegister(t);
    final paired = await pairedIdentity(t, register);
    await startHandheldApp(
      t,
      register,
      camera: FakeCamera(),
      ids: paired.ids,
      version: () => '1.16.0',
      prepare: _becomeHandheld(paired.number),
    );
    await handheldUntil(t, _key('hh-version'));
    await _settle(t);
    await _match(t, 'version');
    await endHandheldApp(t, register);
  });
}
