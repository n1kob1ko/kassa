// Die festen Texte des Küchenbons in der Küchensprache, unabhängig von der
// Bediensprache.

import '../core/app_language.dart';
import '../domain/kitchen_ticket.dart';
import '../domain/station.dart';
import '../l10n/generated/l10n.dart';

KitchenTexts kitchenTextsFor(AppLanguage language) {
  final l10n = lookupL10n(language.locale);
  return KitchenTexts(
    title: l10n.kitchenTitle,
    voided: l10n.kitchenVoided,
    copy: l10n.kitchenCopy,
    sample: l10n.kitchenSample,
    table: (n) => l10n.kitchenTable(n),
    counter: (n) => l10n.kitchenCounter(n),
    movedTo: (from, to) => l10n.kitchenMovedTo(from, to),
    station: (key) => switch (key) {
      kitchenStation => l10n.kitchenTitle,
      'bar' => l10n.kitchenStationBar,
      'schank' => l10n.kitchenStationSchank,
      'grill' => l10n.kitchenStationGrill,
      'pizza' => l10n.kitchenStationPizza,
      'sushi' => l10n.kitchenStationSushi,
      'cold' => l10n.kitchenStationCold,
      'dessert' => l10n.kitchenStationDessert,
      'kitchen2' => l10n.kitchenStationKitchen2,
      _ => key.toUpperCase(),
    },
    courseHold: (n) => l10n.kitchenCourseHold(n),
    call: l10n.kitchenCall,
    course: (n) => l10n.kitchenCourse(n),
  );
}
