// Die offenen Punkte aus Stufe 3a zu Stationen und Druck (Spec 5.4, Punkte
// 1, 3 und 4): die Suche nach dem Drucker einer Station, der Grund je
// Station im Hinweis über dem Bon, "Küchenbon noch einmal" mit der Station,
// die gescheitert ist. Punkt 11 steht in `test/devices/station_printer_test.dart`.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/data/settings_repository.dart';
import 'package:kassa/data/station_settings.dart';
import 'package:kassa/devices/printer.dart';
import 'package:kassa/devices/printer_discovery.dart';
import 'package:kassa/domain/cart.dart';
import 'package:kassa/domain/order.dart';
import 'package:kassa/domain/station.dart';
import 'package:kassa/features/kassa/late_kitchen.dart';
import 'package:kassa/features/orders/order_kitchen.dart';
import 'package:kassa/l10n/generated/l10n.dart';
import 'package:material_ui/material_ui.dart';

import '../support/demo_fixtures.dart';
import '../support/fake_devices.dart';
import '../support/kassa_pump.dart';
import '../support/orders.dart';
import '../support/pump.dart' show memoryOverrides;
import '../support/settings_pump.dart';
import '../support/station_rig.dart';
import '../support/stations.dart';

Finder _key(String key) => find.byKey(Key(key));

Finder _in(Finder of, String text) =>
    find.descendant(of: of, matching: find.text(text));

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(_key(key));
  await t.pumpAndSettle();
  await t.tap(_key(key));
  await t.pumpAndSettle();
}

const _lan = FoundPrinter(
  kind: PrinterKind.network,
  name: 'Bar 192.168.1.70',
  address: '192.168.1.70:9100',
);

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

const _paperOut = 'Drucker nicht bereit. Das Papier ist leer.';
const _unreachable = 'Drucker nicht bereit. Ist er eingeschaltet und verbunden?';

void main() {
  testWidgets('Punkt 1: Einstellungen öffnen mit Bar "Eigener Drucker" ohne '
      'Drucker: die Suche startet nicht; "Drucker suchen" startet sie '
      'einmal', (t) async {
    final discovery = FakeDiscovery(foundNetwork: [_lan]);
    await pumpAppLoggedInAsChef(t, discovery: discovery);
    await setSettings(
      t,
      (s) => s.copyWith(
        stations: const [Station(key: 'bar', ownPrinter: true)],
      ),
    );
    await openSettings(t);
    await t.ensureVisible(_key('station-block-bar'));
    await t.pumpAndSettle();
    expect(discovery.calls, isEmpty);
    // Die Auswahl steht offen; wo sonst die Liste stünde, steht die Taste.
    expect(_key('station-printer-bar-panel'), findsOneWidget);
    expect(_key('station-printer-bar-searching'), findsNothing);
    expect(_key('station-printer-bar-found-192.168.1.70:9100'), findsNothing);
    expect(_key('station-printer-search-bar'), findsOneWidget);
    expect(
      _in(_key('station-printer-search-bar'), 'Drucker suchen'),
      findsOneWidget,
    );
    expect(
      t.getSize(_key('station-printer-search-bar')).height,
      greaterThanOrEqualTo(48),
    );
    await _tap(t, 'station-printer-search-bar');
    expect(discovery.calls, ['network']);
    expect(
      _key('station-printer-bar-found-192.168.1.70:9100'),
      findsOneWidget,
    );
    expect(_key('station-printer-search-bar'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Punkt 1: Tipp auf "Eigener Drucker" startet die Suche '
      'einmal', (t) async {
    final discovery = FakeDiscovery(foundNetwork: [_lan]);
    await pumpAppLoggedInAsChef(t, discovery: discovery);
    await setSettings(
      t,
      (s) => s.copyWith(stations: const [Station(key: 'bar')]),
    );
    await openSettings(t);
    expect(discovery.calls, isEmpty);
    await _tap(t, 'station-printer-own-bar');
    expect(discovery.calls, ['network']);
    expect(
      _key('station-printer-bar-found-192.168.1.70:9100'),
      findsOneWidget,
    );
    expect(_key('station-printer-search-bar'), findsNothing);
    // Bondrucker und Küche suchen beim Öffnen nicht (wie in 1.14.0).
    expect(_key('printer-panel'), findsNothing);
    expect(_key('kitchen-printer-panel'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Punkt 3: Küche "Papier leer" und Bar "nicht erreichbar": der '
      'Hinweis nennt "Papier leer"; nach dem Nachdruck der Küche "nicht '
      'erreichbar"', (t) async {
    final rig = StationRig();
    await pumpKassa(
      t,
      overrides: [
        ...await memoryOverrides(printer: rig.receipt),
        ...rig.overrides,
      ],
    );
    await setSettings(t, rig.settings);
    final kitchenHold = rig.kitchen.hold = Completer<void>();
    final barHold = rig.bar.hold = Completer<void>();
    await tapItem(t, 'cola');
    await _bowl(t);
    await _tap(t, 'pay-cash');
    await _tap(t, 'finish-sale');
    await _tap(t, 'next-customer');
    // Die Bar meldet sich zuerst, die Küche danach.
    rig.bar
      ..next = const PrintOutcome.failed(PrintProblem.unreachable)
      ..hold = null;
    barHold.complete();
    await t.pumpAndSettle();
    rig.kitchen
      ..next = const PrintOutcome.failed(PrintProblem.paperOut)
      ..hold = null;
    kitchenHold.complete();
    await t.pumpAndSettle();

    final late = _key('late-kitchen');
    expect(_in(late, 'Küchenbon nicht gedruckt: Bar, Küche'), findsOneWidget);
    expect(_in(late, _paperOut), findsOneWidget);
    expect(_in(late, _unreachable), findsNothing);
    final ticket = containerOf(t).read(lateKitchenProvider).single;
    expect(ticket.problemOf(kitchenStation), PrintProblem.paperOut);
    expect(ticket.problemOf('bar'), PrintProblem.unreachable);

    // Die Küche druckt jetzt, die Bar noch nicht.
    rig.kitchen.next = const PrintOutcome.ok();
    await _tap(t, 'late-kitchen-reprint');
    expect(_in(late, 'Küchenbon nicht gedruckt: Bar'), findsOneWidget);
    expect(_in(late, _unreachable), findsOneWidget);
    expect(_in(late, _paperOut), findsNothing);
    final after = containerOf(t).read(lateKitchenProvider).single;
    expect(after.stations, {'bar'});
    expect(after.problems, {'bar': PrintProblem.unreachable});
    expect(t.takeException(), isNull);
  });

  test('Punkt 4b: reprintRoundAt: Küche gut, Bar scheitert → station bar; '
      'beide gut → station null; reprintRound liefert wie bisher', () async {
    final rig = StationRig();
    final c = ProviderContainer(
      overrides: [
        ...await memoryOverrides(printer: rig.receipt),
        ...rig.overrides,
      ],
    );
    addTearDown(c.dispose);
    final repo = c.read(settingsRepositoryProvider);
    await repo.save(rig.settings(await repo.current()));
    await placeWithCourses(c.read(orderRepositoryProvider));
    final kitchen = c.read(orderKitchenProvider);

    rig.bar.next = const PrintOutcome.failed(PrintProblem.unreachable);
    final failed = await kitchen.reprintRoundAt(tisch5GaengeId, 1);
    expect(failed, isNotNull);
    expect(failed!.outcome.ok, isFalse);
    expect(failed.outcome.problem, PrintProblem.unreachable);
    expect(failed.station, 'bar');
    final old = await kitchen.reprintRound(tisch5GaengeId, 1);
    expect(old?.ok, isFalse);
    expect(old?.problem, PrintProblem.unreachable);

    // Die Küche scheitert: die Küche.
    rig.bar.next = const PrintOutcome.ok();
    rig.kitchen.next = const PrintOutcome.failed(PrintProblem.paperOut);
    final kitchenFailed = await kitchen.reprintRoundAt(tisch5GaengeId, 1);
    expect(kitchenFailed!.outcome.problem, PrintProblem.paperOut);
    expect(kitchenFailed.station, kitchenStation);

    rig.kitchen.next = const PrintOutcome.ok();
    final ok = await kitchen.reprintRoundAt(tisch5GaengeId, 1);
    expect(ok!.outcome.ok, isTrue);
    expect(ok.station, isNull);
    expect((await kitchen.reprintRound(tisch5GaengeId, 1))?.ok, isTrue);

    // Eine Runde, die es nicht gibt: null wie bei reprintRound.
    expect(await kitchen.reprintRoundAt(tisch5GaengeId, 9), isNull);
    expect(await kitchen.reprintRound(tisch5GaengeId, 9), isNull);

    // Keine Station druckt: notSetUp, ohne Station.
    await repo.save(
      (await repo.current()).copyWith(
        kitchenMode: KitchenMode.off,
        stations: const [],
        categoryStations: const {},
      ),
    );
    final none = await kitchen.reprintRoundAt(tisch5GaengeId, 1);
    expect(none!.outcome.problem, PrintProblem.notSetUp);
    expect(none.station, isNull);
    expect(
      (await kitchen.reprintRound(tisch5GaengeId, 1))?.problem,
      PrintProblem.notSetUp,
    );
  });

  testWidgets('Punkt 4b: scheitert die Bar, nennt der Satz die Bar und ihren '
      'Grund', (t) async {
    final rig = StationRig();
    await pumpRestaurant(t, extra: rig.overrides);
    await setSettings(t, rig.settings);
    await ordersOf(t).placeRound(
      orderId: tisch5Id,
      kind: OrderKind.table,
      number: 5,
      roundId: 'r1',
      lines: const Cart.empty().add(cola).add(huhnBowl, options: [xxl, nudeln]),
      staff: await staffOf(t),
      kitchenOn: true,
      kitchenSkipCategories: const {},
    );
    await t.pumpAndSettle();
    await t.tap(_key('table-tile-5'));
    await t.pumpAndSettle();

    final toast = _key('round-reprint-result');
    rig.bar.next = const PrintOutcome.failed(PrintProblem.unreachable);
    await _tap(t, 'ordered-round-1');
    await _tap(t, 'round-reprint');
    expect(
      _in(toast, 'Küchenbon nicht gedruckt: Bar\n$_unreachable'),
      findsOneWidget,
    );
    expect(find.textContaining('Kein Küchendrucker'), findsNothing);

    // Scheitert die Küche, ist der Satz wie in 1.14.0.
    rig.bar.next = const PrintOutcome.ok();
    rig.kitchen.next = const PrintOutcome.failed(PrintProblem.paperOut);
    await _tap(t, 'ordered-round-1');
    await _tap(t, 'round-reprint');
    expect(_in(toast, _paperOut), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Punkt 4a: Küche aus, Bar mit eigenem Drucker scheitert: der '
      'Satz nennt die Bar und ihren Grund, nicht "Kein Küchendrucker '
      'eingerichtet"', (t) async {
    final de = lookupL10n(const Locale('de'));
    final rig = StationRig(mode: KitchenMode.off);
    await pumpRestaurant(t, extra: rig.overrides);
    await setSettings(t, rig.settings);
    await ordersOf(t).placeRound(
      orderId: tisch5Id,
      kind: OrderKind.table,
      number: 5,
      roundId: 'r1',
      lines: const Cart.empty().add(cola),
      staff: await staffOf(t),
      kitchenOn: false,
      kitchenSkipCategories: const {},
    );
    await t.pumpAndSettle();
    await t.tap(_key('table-tile-5'));
    await t.pumpAndSettle();
    rig.bar.next = const PrintOutcome.failed(PrintProblem.unreachable);
    await _tap(t, 'ordered-round-1');
    await _tap(t, 'round-reprint');
    final toast = _key('round-reprint-result');
    expect(toast, findsOneWidget);
    expect(
      _in(
        toast,
        '${de.stationNotPrinted(de.stationBar)}\n${de.printUnreachable}',
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: toast,
        matching: find.textContaining(de.settingsKitchenNoPrinter),
      ),
      findsNothing,
    );
    expect(rig.kitchen.rasters, isEmpty);
    expect(t.takeException(), isNull);
  });
}
