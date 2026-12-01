// Anmelden am Handgerät (Stufe 4b-1, Task 12, Spec 5.3): PIN wie an der
// Kassa, die Kassa prüft sie (echte Zentrale über Leitungen im Speicher).
// Pause nach fünf falschen PINs, gesperrte Ziffern ohne Verbindung, die
// Sprache nur an diesem Gerät.

import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/app.dart' show appLanguageProvider;
import 'package:kassa/core/app_language.dart';
import 'package:kassa/data/providers.dart';
import 'package:kassa/features/handheld/link_status.dart';
import 'package:kassa/features/login/pin_screen.dart';
import 'package:kassa/features/login/session.dart';
import 'package:kassa/remote/remote_providers.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/remote_harness.dart';

PinCard _card(WidgetTester t) => t.widget<PinCard>(find.byType(PinCard));

Finder _inCard(String text) =>
    find.descendant(of: find.byType(PinCard), matching: find.text(text));

void main() {
  testWidgets(
    'richtige PIN: die Tische stehen, der Kopf nennt Anna; falsche PIN: wie '
    'an der Kassa; fünf falsche: "Noch 60 Sekunden", die Ziffern sind '
    'gesperrt und zählen herunter',
    (t) async {
      final register = await startRegister(t);
      await startPairedHandheld(t, register);
      expect(find.byKey(const Key('handheld-pin')), findsOneWidget);
      expect(_inCard('PIN eingeben'), findsOneWidget);
      expect(_inCard('YICHI'), findsOneWidget);
      expect(_card(t).enabled, isTrue);
      expect(find.byKey(const Key('login-language')), findsOneWidget);
      expect(find.byType(LinkStatus), findsOneWidget);

      // Richtige PIN: die Tische, der Kopf nennt Anna.
      await enterHandheldPin(t, annaPin);
      await handheldUntil(t, find.byKey(const Key('handheld-tables')));
      expect(
        find.descendant(
          of: find.byKey(const Key('hh-header')),
          matching: find.text('Anna'),
        ),
        findsOneWidget,
      );
      final c = handheldContainer(t);
      expect(c.read(sessionProvider)?.name, 'Anna');
      expect(c.read(clientStateProvider).staff?.name, 'Anna');

      // Abmelden: wieder die PIN, niemand angemeldet.
      await t.tap(find.byKey(const Key('hh-logout')));
      await handheldUntil(t, find.byKey(const Key('handheld-pin')));
      await t.pump();
      expect(c.read(sessionProvider), isNull);

      // Falsche PIN: wie an der Kassa.
      await enterHandheldPin(t, '9999');
      expect(_inCard('Diese PIN kennt die Kassa nicht.'), findsOneWidget);
      expect(_card(t).hintIsError, isTrue);
      expect(_card(t).filled, 0);
      expect(_card(t).enabled, isTrue);

      // Drei weitere falsche: noch keine Pause.
      for (var i = 0; i < 3; i++) {
        await enterHandheldPin(t, '9999');
        expect(_inCard('Diese PIN kennt die Kassa nicht.'), findsOneWidget);
      }
      // Die fünfte: eine Minute Pause, die Ziffern sind gesperrt.
      await enterHandheldPin(t, '9999');
      await handheldUntil(
        t,
        _inCard('Zu viele falsche PINs. Noch 60 Sekunden.'),
      );
      expect(_card(t).enabled, isFalse);
      expect(_card(t).hintIsError, isTrue);
      await t.tap(find.byKey(const Key('key-1')), warnIfMissed: false);
      await t.pump();
      expect(_card(t).filled, 0);

      // Sie zählt herunter.
      for (var i = 0; i < 21; i++) {
        await handheldTick(t);
      }
      expect(_inCard('Zu viele falsche PINs. Noch 59 Sekunden.'), findsOneWidget);
      for (var i = 0; i < 20; i++) {
        await handheldTick(t);
      }
      expect(_inCard('Zu viele falsche PINs. Noch 58 Sekunden.'), findsOneWidget);
      expect(_card(t).enabled, isFalse);
      expect(c.read(sessionProvider), isNull);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );

  testWidgets(
    'ohne Verbindung sind die Ziffern gesperrt; die Sprache lässt sich '
    'wählen und gilt nur an diesem Gerät',
    (t) async {
      final register = await startRegister(t);
      await startPairedHandheld(t, register);
      final c = handheldContainer(t);

      // Sprache: Englisch, nur an diesem Gerät.
      await t.tap(find.byKey(const Key('login-language')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('language-en')));
      await handheldUntil(t, _inCard('Enter PIN'));
      await t.pumpAndSettle();
      expect(c.read(appLanguageProvider), AppLanguage.en);
      expect(
        (await handheldRun(t, c.read(settingsRepositoryProvider).current()))
            .language,
        AppLanguage.en,
      );
      // An der Kassa: Deutsch wie vorher, kein Auftrag kam an.
      expect(
        (await handheldRun(t, register.settings.current())).language,
        AppLanguage.de,
      );
      expect(register.runner.runs, isEmpty);
      await t.tap(find.byKey(const Key('login-language')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('language-de')));
      await handheldUntil(t, _inCard('PIN eingeben'));
      await t.pumpAndSettle();

      // Die Verbindung reißt ab: die Ziffern sind gesperrt.
      expect(_card(t).enabled, isTrue);
      register.reachable = false;
      register.halt();
      await handheldUntil(t, _inCard('Keine Verbindung zur Kassa'));
      expect(
        find.descendant(
          of: find.byType(LinkStatus),
          matching: find.text('Keine Verbindung zur Kassa'),
        ),
        findsOneWidget,
      );
      expect(_card(t).enabled, isFalse);
      expect(_card(t).hintIsError, isTrue);
      for (final d in ['1', '1', '1', '1']) {
        await t.tap(find.byKey(Key('key-$d')), warnIfMissed: false);
        await t.pump();
      }
      expect(_card(t).filled, 0);
      expect(c.read(sessionProvider), isNull);
      expect(find.byKey(const Key('handheld-tables')), findsNothing);
      expect(t.takeException(), isNull);
      await endHandheldApp(t, register);
    },
  );
}
