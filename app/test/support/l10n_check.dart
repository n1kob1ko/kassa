// Prüfungen für jeden Bildschirm in jeder Sprache (Stufe 3a, Task 16): nichts
// läuft über, kein Text ist abgeschnitten, keine Tippfläche unter 48 dp, in
// Arabisch liest der Bildschirm von rechts nach links und Beträge stehen von
// links nach rechts, und kein deutscher Text der Kassa bleibt in einer anderen
// Sprache stehen. Dieselben Prüfungen wie in `features/l10n_orders_test.dart`
// (dort sind sie nicht öffentlich).

import 'dart:convert';
import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kassa/core/app_language.dart';
import 'package:material_ui/material_ui.dart';

/// Die Texte einer ARB-Datei ohne Platzhalter, nach Schlüssel.
Map<String, String> arbTexts(String code) {
  final json = jsonDecode(
    File('lib/l10n/app_$code.arb').readAsStringSync(),
  ) as Map<String, dynamic>;
  return {
    for (final MapEntry(:key, :value) in json.entries)
      if (!key.startsWith('@') && value is String && !value.contains('{'))
        key: value,
  };
}

/// Je Sprache außer Deutsch: jeder deutsche Text der Kassa, der in dieser
/// Sprache anders heißt. Steht er am Bildschirm, ist er stehen geblieben.
final Map<AppLanguage, Set<String>> _germanOnly = () {
  final de = arbTexts('de');
  return {
    for (final language in AppLanguage.values)
      if (language != AppLanguage.de)
        language: () {
          final other = arbTexts(language.name);
          return {
            for (final MapEntry(:key, :value) in de.entries)
              if (other[key] != null && other[key] != value) value,
          };
        }(),
  };
}();

/// Je Sprache außer Deutsch: jeder deutsche Satz der Kassa mit Platzhaltern
/// ("{count} offen", "Tisch {number}"), der in dieser Sprache anders heißt,
/// als Muster: die Platzhalter beliebig, der Rest wörtlich. Ohne Mehrzahl-
/// und Auswahl-Formen, und nur mit mindestens vier Buchstaben außerhalb der
/// Platzhalter.
final Map<AppLanguage, List<RegExp>> _germanPatterns = () {
  Map<String, String> all(String code) => {
    for (final MapEntry(:key, :value) in (jsonDecode(
      File('lib/l10n/app_$code.arb').readAsStringSync(),
    ) as Map<String, dynamic>).entries)
      if (!key.startsWith('@') && value is String) key: value,
  };
  final placeholder = RegExp(r'\{\w+\}');
  final de = {
    for (final MapEntry(:key, :value) in all('de').entries)
      if (value.contains(placeholder) &&
          !value.contains(RegExp(r'\{\w+,')) &&
          RegExp(
                r'\p{L}',
                unicode: true,
              ).allMatches(value.replaceAll(placeholder, '')).length >=
              4)
        key: value,
  };
  RegExp pattern(String template) => RegExp(
    '^${template.split(placeholder).map(RegExp.escape).join('.+?')}\$',
    dotAll: true,
  );
  return {
    for (final language in AppLanguage.values)
      if (language != AppLanguage.de)
        language: () {
          final other = all(language.name);
          return [
            for (final MapEntry(:key, :value) in de.entries)
              if (other[key] != null && other[key] != value) pattern(value),
          ];
        }(),
  };
}();

/// Der Name der App im Kopf, in jeder Sprache gleich.
const _appName = 'Kassa';

/// Ein Betrag wie "24,70 €" oder "−3,15 €".
final _amount = RegExp(r'[−-]?[0-9][0-9.]*,[0-9]{2} €');

/// Ein Bild der Tour.
typedef Look = Future<void> Function(String screen, Finder root);

/// Prüft jedes Bild: kein Überlauf, kein abgeschnittener Text, Tippflächen,
/// Richtung, stehen gebliebenes Deutsch. [sameAsGerman] sind Wörter, die in
/// dieser Sprache laut Wörterbuch so heißen wie auf Deutsch (der Name der
/// Station "Bar" in Englisch): sie zählen nicht als stehen geblieben. Die
/// Texte in [skipClipCheckIn] werden nicht auf Abschneiden geprüft (nur dort,
/// wo ein anderer Test es streng prüft).
Future<void> checkScreen(
  WidgetTester t,
  AppLanguage language,
  String at,
  String screen,
  Finder root, {
  Set<String> sameAsGerman = const {},
  Finder? skipClipCheckIn,
}) async {
  final where = '$at $screen';
  final error = t.takeException();
  expect(error, isNull, reason: '$where: $error');
  expect(root, findsWidgets, reason: where);

  // Geprüft wird jeder Text des neuen Bildschirms (seine Mitte liegt in
  // [root]); was daneben aus 1.12.0 steht, prüfen die Tests von damals.
  final area = t.getRect(root.first);
  final texts = <String>[];
  final skipped = skipClipCheckIn == null
      ? <Element>{}
      : find
            .descendant(of: skipClipCheckIn, matching: find.byType(RichText))
            .evaluate()
            .toSet();
  for (final element in find.byType(RichText).evaluate()) {
    final box = element.renderObject;
    if (box is! RenderParagraph || !box.attached || !box.hasSize) continue;
    if (box.size.isEmpty) continue;
    final text = box.text.toPlainText();
    final rect = MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
    if (!area.contains(rect.center)) continue;
    texts.add(text);
    final parent = box.parent;
    final overhangs = parent is RenderStack && parent.clipBehavior == Clip.none;
    if (parent is RenderBox && parent.hasSize && !overhangs) {
      final outer = MatrixUtils.transformRect(
        parent.getTransformTo(null),
        Offset.zero & parent.size,
      );
      expect(
        outer.inflate(0.5).contains(rect.topLeft) &&
            outer.inflate(0.5).contains(rect.bottomRight),
        isTrue,
        reason: '$where: "$text" ragt aus seinem Rahmen ($rect in $outer)',
      );
    }
    // Beträge von links nach rechts: der ganze Absatz, oder der Betrag als
    // eigener Abschnitt im Satz.
    if (language.isRtl && box.textDirection != TextDirection.ltr) {
      for (final m in _amount.allMatches(text)) {
        final before = m.start > 0 ? text[m.start - 1] : '';
        final after = m.end < text.length ? text[m.end] : '';
        expect(
          before == '\u2066' && after == '\u2069',
          isTrue,
          reason: '$where: Betrag "${m[0]}" in "$text" steht von rechts',
        );
      }
    }
    if (box.overflow == TextOverflow.ellipsis || skipped.contains(element)) {
      continue;
    }
    final needed = box.getMinIntrinsicHeight(box.size.width);
    expect(
      box.didExceedMaxLines || needed > box.size.height + 0.5,
      isFalse,
      reason: '$where: "$text" ist abgeschnitten',
    );
    if (box.maxLines == 1 || !box.softWrap) {
      expect(
        box.getMaxIntrinsicWidth(double.infinity),
        lessThanOrEqualTo(box.size.width + 0.5),
        reason: '$where: "$text" ist abgeschnitten',
      );
    }
  }

  // Richtung des Bildschirms.
  expect(
    Directionality.of(t.element(root.first)),
    language.isRtl ? TextDirection.rtl : TextDirection.ltr,
    reason: where,
  );

  // Kein deutscher Text der Kassa in einer anderen Sprache.
  // Ausgenommen ist der Name der App im Kopf ("Kassa", `app_header.dart`):
  // Er steht in jeder Sprache so, wie in 1.12.0.
  final german = _germanOnly[language];
  if (german != null) {
    final left = [
      for (final text in texts)
        if (text != _appName &&
            !sameAsGerman.contains(text) &&
            german.contains(text.replaceAll(RegExp('[\u2066-\u2069]'), '')))
          text,
    ];
    expect(left, isEmpty, reason: '$where: deutscher Text stehen geblieben');
    final sentences = [
      for (final text in texts)
        if (_germanPatterns[language]!.any(
          (p) => p.hasMatch(text.replaceAll(RegExp('[\u2066-\u2069]'), '')),
        ))
          text,
    ];
    expect(
      sentences,
      isEmpty,
      reason: '$where: deutscher Satz stehen geblieben',
    );
  }

  // Jede Tippfläche im neuen Bildschirm mindestens 48 × 48 dp.
  final small = smallTapTargets(t, area);
  expect(small, isEmpty, reason: '$where: Tippfläche unter 48 dp');
}

/// Die Tippflächen (Knoten mit Tippen oder langem Drücken), deren Mitte in
/// [area] liegt und die kleiner als 48 × 48 dp sind. Wie
/// `androidTapTargetGuideline`, nur auf [area] beschränkt: Der Rest des
/// Bildschirms (etwa die Einstellungen aus 1.12.0 neben den neuen Karten)
/// gehört nicht zu dieser Prüfung. Ausgelassen wird, was am Rand des
/// Bildschirms oder einer Rollfläche steht (halb verdeckt), wie dort.
List<String> smallTapTargets(WidgetTester t, Rect area) {
  bool atBoundary(Rect child, Rect parent) =>
      !(child.left - parent.left > 0.001 &&
          parent.right - child.right > 0.001 &&
          child.top - parent.top > 0.001 &&
          parent.bottom - child.bottom > 0.001);
  final found = <String>[];
  for (final view in t.binding.renderViews) {
    final ratio = view.flutterView.devicePixelRatio;
    final screen = Offset.zero & view.flutterView.physicalSize;
    void visit(SemanticsNode node) {
      node.visitChildren((child) {
        visit(child);
        return true;
      });
      if (node.isMergedIntoParent) return;
      final data = node.getSemanticsData();
      if ((!data.hasAction(SemanticsAction.tap) &&
              !data.hasAction(SemanticsAction.longPress)) ||
          data.flagsCollection.isHidden ||
          data.flagsCollection.isLink) {
        return;
      }
      var bounds = node.rect;
      for (SemanticsNode? n = node; n != null; n = n.parent) {
        final transform = n.transform;
        if (transform != null) {
          bounds = MatrixUtils.transformRect(transform, bounds);
        }
        if (n.flagsCollection.hasImplicitScrolling &&
            atBoundary(bounds, n.rect)) {
          return;
        }
      }
      if (atBoundary(bounds, screen)) return;
      final logical = Rect.fromLTRB(
        bounds.left / ratio,
        bounds.top / ratio,
        bounds.right / ratio,
        bounds.bottom / ratio,
      );
      if (!area.contains(logical.center)) return;
      if (logical.width < 48 - 0.01 || logical.height < 48 - 0.01) {
        found.add('"${data.label}" ${logical.size}');
      }
    }

    visit(view.owner!.semanticsOwner!.rootSemanticsNode!);
  }
  return found;
}
