// Der Schnappschuss einer bestellten Zeile: Name, Preis, Satz, Pfand und
// Kategorie, wie sie beim Bestellen waren. Ändert sich die Speisekarte
// später, ändert sich die Zeile nicht. Reines Dart.

import 'catalog.dart';

/// Eine gewählte Option, wie sie beim Bestellen war.
class OrderOptionSnapshot {
  const OrderOptionSnapshot({
    required this.id,
    required this.groupName,
    required this.name,
    required this.surchargeCents,
    this.taxRate,
    this.depositCents,
  });

  final String id;
  final String groupName;
  final String name;
  final int surchargeCents;

  /// Eigener Steuersatz der Option, sonst gilt der des Artikels.
  final TaxRate? taxRate;

  /// Eigenes Pfand der Option, sonst keines.
  final int? depositCents;

  Map<String, dynamic> toJson() => {
    'id': id,
    'groupName': groupName,
    'name': name,
    'surchargeCents': surchargeCents,
    if (taxRate != null) 'taxPercent': taxRate!.percent,
    if (depositCents != null) 'depositCents': depositCents,
  };

  static OrderOptionSnapshot? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final groupName = raw['groupName'];
    final name = raw['name'];
    final surcharge = raw['surchargeCents'];
    if (id is! String || groupName is! String || name is! String) return null;
    if (surcharge is! int) return null;
    TaxRate? rate;
    if (raw['taxPercent'] != null) {
      rate = _rateOf(raw['taxPercent']);
      if (rate == null) return null;
    }
    final deposit = raw['depositCents'];
    if (deposit != null && deposit is! int) return null;
    return OrderOptionSnapshot(
      id: id,
      groupName: groupName,
      name: name,
      surchargeCents: surcharge,
      taxRate: rate,
      depositCents: deposit as int?,
    );
  }
}

TaxRate? _rateOf(Object? percent) {
  if (percent is! int) return null;
  for (final r in TaxRate.values) {
    if (r.percent == percent) return r;
  }
  return null;
}

/// Eine bestellte Zeile, eingefroren.
class OrderLineSnapshot {
  const OrderLineSnapshot({
    required this.itemId,
    required this.name,
    this.info,
    required this.priceCents,
    required this.taxRate,
    required this.depositCents,
    required this.categoryId,
    this.options = const [],
  });

  final String itemId;
  final String name;
  final String? info;

  /// Preis des Artikels ohne Aufpreise der Optionen.
  final int priceCents;
  final TaxRate taxRate;

  /// Pfand des Artikels ohne Pfand der Optionen.
  final int depositCents;
  final String categoryId;
  final List<OrderOptionSnapshot> options;

  /// Der Artikel wie bestellt. Er hat keinen Katalog mehr: Stelle 0, keine
  /// Vorlage.
  Item get item => Item(
    id: itemId,
    name: name,
    priceCents: priceCents,
    categoryId: categoryId,
    taxRate: taxRate,
    depositCents: depositCents,
    info: info,
    position: 0,
  );

  List<ModifierOption> get modifierOptions => [
    for (final o in options)
      ModifierOption(
        id: o.id,
        name: o.name,
        surchargeCents: o.surchargeCents,
        taxRate: o.taxRate,
        depositCents: o.depositCents,
      ),
  ];

  /// Options-Id → Gruppenname.
  Map<String, String> get groupNames => {
    for (final o in options) o.id: o.groupName,
  };

  Map<String, dynamic> toJson() => {
    'itemId': itemId,
    'name': name,
    if (info != null) 'info': info,
    'priceCents': priceCents,
    'taxPercent': taxRate.percent,
    'depositCents': depositCents,
    'categoryId': categoryId,
    'options': [for (final o in options) o.toJson()],
  };

  /// null bei allem Unlesbaren: fehlendes Feld, falscher Typ, unbekannter
  /// Satz. Wirft nie.
  static OrderLineSnapshot? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final itemId = raw['itemId'];
    final name = raw['name'];
    final info = raw['info'];
    final price = raw['priceCents'];
    final deposit = raw['depositCents'];
    final categoryId = raw['categoryId'];
    final rawOptions = raw['options'];
    if (itemId is! String || name is! String) return null;
    if (info != null && info is! String) return null;
    if (price is! int || deposit is! int || categoryId is! String) return null;
    if (rawOptions is! List) return null;
    final rate = _rateOf(raw['taxPercent']);
    if (rate == null) return null;
    final options = <OrderOptionSnapshot>[];
    for (final o in rawOptions) {
      final parsed = OrderOptionSnapshot.fromJson(o);
      if (parsed == null) return null;
      options.add(parsed);
    }
    return OrderLineSnapshot(
      itemId: itemId,
      name: name,
      info: info as String?,
      priceCents: price,
      taxRate: rate,
      depositCents: deposit,
      categoryId: categoryId,
      options: List.unmodifiable(options),
    );
  }
}
