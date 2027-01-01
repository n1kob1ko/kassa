// 1.23.0: Die Imbisskasse zeigt keine Wahl der Art der Kassa und nennt sich
// in der Versionszeile; Gastro und "alle" zeigen die Wahl wie bisher.

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_info.dart';
import 'package:kassa/core/app_language.dart' show RegisterKind;
import 'package:kassa/core/edition.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/domain/business_plan.dart';
import 'package:material_ui/material_ui.dart';

import '../support/kassa_pump.dart';
import '../support/settings_pump.dart';

void main() {
  testWidgets('Imbisskasse: keine Karte "Art der Kassa", Versionszeile '
      '"Kassa Imbiss", Angebot Imbiss auch ungekoppelt', (t) async {
    await pumpSettings(
      t,
      extra: [editionProvider.overrideWithValue(AppEdition.imbiss)],
    );
    expect(find.byKey(const Key('register-kind-section')), findsNothing);
    expect(find.text('Kassa Imbiss Version $appVersion'), findsOneWidget);
    expect(containerOf(t).read(planProvider), BusinessPlan.imbiss);
  });

  testWidgets('Imbisskasse auf Restaurant (aus dem Update) stellt sich ohne '
      'offene Bestellung auf Imbiss', (t) async {
    await pumpSettings(
      t,
      extra: [editionProvider.overrideWithValue(AppEdition.imbiss)],
    );
    final repo = containerOf(t).read(settingsRepositoryProvider);
    await repo.save(
      (await repo.current()).copyWith(registerKind: RegisterKind.restaurant),
    );
    await t.pumpAndSettle();
    expect((await repo.current()).registerKind, RegisterKind.imbiss);
  });

  testWidgets('Gastrokasse: Karte "Art der Kassa" wie bisher, Versionszeile '
      '"Kassa Gastro"', (t) async {
    await pumpSettings(
      t,
      extra: [editionProvider.overrideWithValue(AppEdition.gastro)],
    );
    expect(find.byKey(const Key('register-kind-section')), findsOneWidget);
    expect(find.text('Kassa Gastro Version $appVersion'), findsOneWidget);
    expect(containerOf(t).read(planProvider), isNull);
  });
}
