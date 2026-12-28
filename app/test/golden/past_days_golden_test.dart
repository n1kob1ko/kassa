import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart';
import 'package:kassa/core/clock.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/features/login/session.dart';
import 'package:material_ui/material_ui.dart';

import '../support/bons_pump.dart';
import '../support/close_pump.dart';
import '../support/kassa_pump.dart';
import '../support/overview_pump.dart';
import '../support/pump.dart';

// Bildvergleich "Frühere Tage" (Abschluss) und "Tag wählen" (Bons). Neu
// erzeugen mit
// `flutter test --update-goldens test/golden/past_days_golden_test.dart`.

Future<void> _close(WidgetTester t, FixedClock clock) async {
  final c = containerOf(t);
  final days = c.read(dayRepositoryProvider);
  final summary = (await days.summary())!;
  await days.close(
    countedCents: summary.expectedCashCents,
    leftInDrawerCents: summary.expectedCashCents,
    staff: c.read(sessionProvider)!,
  );
  clock.value = clock.value.add(const Duration(days: 1));
}

/// Drei abgeschlossene Tage (ein, drei und zwei Verkäufe), heute offen.
Future<void> _days(
  WidgetTester t, {
  Brightness brightness = Brightness.light,
}) async {
  final clock = FixedClock(DateTime(2026, 12, 19, 10, 30));
  await pumpClose(
    t,
    floatCents: 15000,
    openArea: false,
    clock: clock,
    brightness: brightness,
  );
  await setUpPrinter(t);
  await _close(t, clock);
  for (final n in [3, 2]) {
    for (var i = 0; i < n; i++) {
      await sellCash(t, cart: bowlCart());
    }
    await _close(t, clock);
  }
  await sellCash(t, cart: bowlCart());
}

void main() {
  testWidgets('Abschluss, Frühere Tage (hell)', (t) async {
    await _days(t);
    await openClose(t);
    await t.tap(find.byKey(const Key('segment-Frühere Tage')));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await expectLater(
      find.byType(KassaApp),
      matchesGoldenFile('goldens/abschluss_fruehere_tage_hell.png'),
    );
  });

  testWidgets('Abschluss, Frühere Tage gedruckt (dunkel)', (t) async {
    await _days(t, brightness: Brightness.dark);
    await openClose(t);
    await t.tap(find.byKey(const Key('segment-Frühere Tage')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('print-past-day')));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await expectLater(
      find.byType(KassaApp),
      matchesGoldenFile('goldens/abschluss_fruehere_tage_gedruckt_dunkel.png'),
    );
  });

  testWidgets('Bons, Tag wählen (hell)', (t) async {
    await _days(t);
    await t.tap(find.byKey(const Key('tab-Bons')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('bons-day-choose')));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await expectLater(
      find.byType(KassaApp),
      matchesGoldenFile('goldens/bons_tag_waehlen_hell.png'),
    );
  });
}
