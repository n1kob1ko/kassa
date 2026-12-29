// Katalog der Kassa: Kategorien, Artikel, Auswahl-Vorlagen.
// Reines Dart, ohne Flutter und ohne Datenbank.

import 'dart:math';

import 'business_info.dart';
import 'staff.dart';

export 'business_info.dart';

enum TaxRate {
  normal(20),
  reduced1(10),
  reduced2(13),
  zero(0),
  special(19);

  const TaxRate(this.percent);

  final int percent;

  /// Wirft [ArgumentError], wenn der Satz nicht erlaubt ist.
  static TaxRate fromPercent(int p) {
    for (final rate in values) {
      if (rate.percent == p) return rate;
    }
    throw ArgumentError.value(p, 'p', 'Steuersatz nicht erlaubt');
  }
}

enum ItemTag { vegan, spicy }

/// Die Sätze, die beim Anlegen und Ändern als Tasten erscheinen (1.22.0).
/// 19 % nur bei einem Artikel, der ihn schon hat.
const editableTaxRates = [
  TaxRate.normal,
  TaxRate.reduced1,
  TaxRate.reduced2,
  TaxRate.zero,
];

/// Längster Name eines am Tablet angelegten Artikels oder einer Kategorie.
const maxCatalogNameLength = 60;

/// Höchster Preis, den man am Tablet eingeben kann (wie der Server).
const maxItemPriceCents = 9999999;

/// Eine neue Kennung für einen Artikel oder eine Kategorie, die am Tablet
/// entsteht: `k-` und 12 Zeichen aus a-z und 0-9.
String newCatalogId([Random? random]) {
  const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
  final r = random ?? Random.secure();
  return 'k-${List.generate(12, (_) => chars[r.nextInt(chars.length)]).join()}';
}

/// Der Name nach dem Kürzen der Leerzeichen am Rand, oder `null`, wenn er
/// leer oder länger als [maxCatalogNameLength] ist.
String? cleanCatalogName(String raw) {
  final name = raw.trim();
  // Zählt Unicode-Zeichen wie das Textfeld (name_entry.dart) und bleibt so
  // unter der Grenze des Servers (120 UTF-16-Einheiten).
  if (name.isEmpty || name.runes.length > maxCatalogNameLength) {
    return null;
  }
  return name;
}

/// Der Satz, den die meisten [items] haben; bei Gleichstand der höhere,
/// ohne Artikel 20 %. Vorschlag für einen neuen Artikel der Kategorie.
TaxRate usualTaxRate(Iterable<Item> items) {
  final counts = <TaxRate, int>{};
  for (final i in items) {
    counts[i.taxRate] = (counts[i.taxRate] ?? 0) + 1;
  }
  if (counts.isEmpty) return TaxRate.normal;
  final best = counts.entries.toList()
    ..sort((a, b) {
      final byCount = b.value.compareTo(a.value);
      return byCount != 0 ? byCount : b.key.percent.compareTo(a.key.percent);
    });
  return best.first.key;
}

class Category {
  const Category({
    required this.id,
    required this.name,
    required this.position,
  });

  final String id;
  final String name;
  final int position;
}

class Item {
  const Item({
    required this.id,
    required this.name,
    required this.priceCents,
    required this.categoryId,
    required this.taxRate,
    this.depositCents = 0,
    this.tags = const {},
    this.info,
    this.templateId,
    this.favorite = false,
    this.inSale = true,
    this.photoPath,
    this.photoColor,
    required this.position,
    this.allergens,
  });

  final String id;
  final String name;
  final int priceCents;
  final String categoryId;
  final TaxRate taxRate;
  final int depositCents;
  final Set<ItemTag> tags;
  final String? info;
  final String? templateId;
  final bool favorite;
  final bool inSale;
  final String? photoPath;

  /// Mittlere Farbe des Fotos (`#rrggbb`), Hintergrund bis es gezeichnet ist.
  final String? photoColor;
  final int position;

  /// Die Buchstaben der Allergene (`allergen.dart`): `null` heißt nicht
  /// erfasst, die leere Menge heißt keine.
  final Set<String>? allergens;

  /// Kopie mit geänderten Feldern. Ein Feld auf `null` zurückzusetzen geht
  /// damit nicht.
  Item copyWith({
    String? name,
    int? priceCents,
    String? categoryId,
    TaxRate? taxRate,
    int? depositCents,
    Set<ItemTag>? tags,
    String? info,
    String? templateId,
    bool? favorite,
    bool? inSale,
    String? photoPath,
    int? position,
  }) => Item(
    id: id,
    name: name ?? this.name,
    priceCents: priceCents ?? this.priceCents,
    categoryId: categoryId ?? this.categoryId,
    taxRate: taxRate ?? this.taxRate,
    depositCents: depositCents ?? this.depositCents,
    tags: tags ?? this.tags,
    info: info ?? this.info,
    templateId: templateId ?? this.templateId,
    favorite: favorite ?? this.favorite,
    inSale: inSale ?? this.inSale,
    photoPath: photoPath ?? this.photoPath,
    photoColor: photoColor,
    position: position ?? this.position,
    allergens: allergens,
  );
}

class ModifierOption {
  const ModifierOption({
    required this.id,
    required this.name,
    this.surchargeCents = 0,
    this.isDefault = false,
    this.taxRate,
    this.depositCents,
  });

  final String id;
  final String name;
  final int surchargeCents;
  final bool isDefault;

  /// Eigener Steuersatz der Option, sonst gilt der des Artikels.
  final TaxRate? taxRate;

  /// Eigenes Pfand der Option, sonst keines.
  final int? depositCents;
}

class ModifierGroup {
  const ModifierGroup({
    required this.id,
    required this.name,
    required this.min,
    required this.max,
    required this.options,
  });

  final String id;
  final String name;
  final int min;

  /// `null` heißt ohne Grenze.
  final int? max;
  final List<ModifierOption> options;
}

class ModifierTemplate {
  const ModifierTemplate({
    required this.id,
    required this.name,
    required this.groups,
  });

  final String id;
  final String name;
  final List<ModifierGroup> groups;
}

class Catalog {
  const Catalog({
    required this.business,
    required this.categories,
    required this.items,
    required this.templates,
    this.staffSeeds = const [],
    this.translations = const {},
    this.allergensGiven = const {},
  });

  final BusinessInfo business;
  final List<Category> categories;
  final List<Item> items;
  final List<ModifierTemplate> templates;
  final List<({String name, String pin, StaffRole role})> staffSeeds;

  /// Übersetzungen aus der Speisekarten-Datei: Name -> Sprachkürzel -> Text.
  /// Nur beim Einlesen gefüllt; die Datenbank hält sie in `translations`.
  final Map<String, Map<String, String>> translations;

  /// Die Kennungen der Artikel, deren Eintrag in der Speisekarten-Datei den
  /// Schlüssel `allergene` hatte (nicht `null`). Nur beim Einlesen gefüllt:
  /// beim Einspielen schreibt nur ihr Wert `Item.allergens`, alle anderen
  /// Artikel behalten, was sie haben.
  final Set<String> allergensGiven;

  /// Abkürzung für `business.name`.
  String get businessName => business.name;

  /// Wirft [StateError], wenn es den Artikel nicht gibt.
  Item item(String id) => items.firstWhere(
    (i) => i.id == id,
    orElse: () => throw StateError('Artikel "$id" gibt es nicht.'),
  );

  ModifierTemplate? templateOf(Item item) {
    final id = item.templateId;
    if (id == null) return null;
    for (final t in templates) {
      if (t.id == id) return t;
    }
    return null;
  }
}

/// Alle Pfand-Beträge über 0 der Speisekarte: von Artikeln im Verkauf und von
/// den Optionen ihrer Auswahl-Vorlagen, ohne Doppelte, aufsteigend. Je Betrag
/// steht im Blatt "Pfand zurück" eine Reihe.
List<int> depositAmounts(Catalog catalog) {
  final amounts = <int>{};
  for (final item in catalog.items) {
    if (!item.inSale) continue;
    if (item.depositCents > 0) amounts.add(item.depositCents);
    for (final g
        in catalog.templateOf(item)?.groups ?? const <ModifierGroup>[]) {
      for (final o in g.options) {
        final cents = o.depositCents ?? 0;
        if (cents > 0) amounts.add(cents);
      }
    }
  }
  return amounts.toList()..sort();
}
