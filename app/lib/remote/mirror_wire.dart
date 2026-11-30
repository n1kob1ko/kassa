// Stufe 4b-1: Speisekarte und Bestellung in der Form, die zum Handgerät geht
// (Spec 5.1, 5.5). Reines Dart, ohne Datenbank.
//
// Die Form ist knapp, weil jedes Byte verschlüsselt durch das WLAN muss:
// kurze Schlüssel, nichts doppelt, Vorgaben fallen weg und kommen beim Lesen
// wieder. Wer eine Zeile ändert, ändert beide Richtungen und den Stempel der
// Speisekarte mit; beide Geräte haben immer dieselbe Version (Spec 5.5).

import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../domain/allergen.dart';
import '../domain/catalog.dart';
import '../domain/order.dart';
import '../domain/order_line_snapshot.dart';
import '../domain/station.dart';

/// Speisekarte ohne Fotos, Adresse und UID: Name des Betriebs, Kategorien,
/// Artikel im Verkauf, Vorlagen der Extras.
///
/// Form: `n` Name des Betriebs, `k` Kategorien als `[id, name]` in ihrer
/// Reihenfolge, `i` Artikel im Verkauf in ihrer Reihenfolge, `t` die
/// Vorlagen, die ein Artikel im Verkauf nutzt. Ein Artikel nennt seine
/// Kategorie (`k`) als Stelle in der Liste der Kategorien und nur, wenn sie
/// sich gegenüber dem Artikel davor ändert; seine Vorlage (`m`) als Stelle in
/// `t`. Die Stelle (`position`) geht nicht mit, die Reihenfolge schon.
Map<String, dynamic> catalogToWire(Catalog c) {
  final categoryIndex = <String, int>{
    for (var n = 0; n < c.categories.length; n++) c.categories[n].id: n,
  };
  final items = [for (final i in c.items) if (i.inSale) i];
  final templates = <ModifierTemplate>[];
  final templateIndex = <String, int>{};
  for (final i in items) {
    final t = c.templateOf(i);
    if (t == null || templateIndex.containsKey(t.id)) continue;
    templateIndex[t.id] = templates.length;
    templates.add(t);
  }
  final wiredItems = <Map<String, dynamic>>[];
  String? previousCategory;
  for (final i in items) {
    wiredItems.add(
      _itemToWire(
        i,
        category: i.categoryId == previousCategory
            ? null
            : categoryIndex[i.categoryId] ?? i.categoryId,
        template: templateIndex[i.templateId],
      ),
    );
    previousCategory = i.categoryId;
  }
  return {
    'n': c.business.name,
    if (c.categories.isNotEmpty)
      'k': [
        for (final k in c.categories) [k.id, k.name],
      ],
    if (wiredItems.isNotEmpty) 'i': wiredItems,
    if (templates.isNotEmpty)
      't': [for (final t in templates) _templateToWire(t)],
  };
}

Map<String, dynamic> _itemToWire(
  Item i, {
  required Object? category,
  required int? template,
}) => {
  'i': i.id,
  'n': i.name,
  'p': i.priceCents,
  'k': ?category,
  if (i.taxRate != TaxRate.normal) 't': i.taxRate.percent,
  if (i.depositCents != 0) 'd': i.depositCents,
  if (i.tags.isNotEmpty)
    'g': [
      for (final t in ItemTag.values)
        if (i.tags.contains(t)) t.name,
    ],
  'f': ?i.info,
  // Eine Vorlage, die es nicht gibt, behält der Artikel als Kennung.
  if (i.templateId != null) 'm': template ?? i.templateId,
  if (i.favorite) 'v': 1,
  // Die Buchstaben ohne Trennzeichen ("ACG"); leer heißt keine.
  if (i.allergens != null)
    'a': [
      for (final l in allergenLetters)
        if (i.allergens!.contains(l)) l,
    ].join(),
};

Map<String, dynamic> _templateToWire(ModifierTemplate t) => {
  'i': t.id,
  if (t.name != t.id) 'n': t.name,
  'g': [
    for (var g = 0; g < t.groups.length; g++)
      _groupToWire(t.groups[g], '${t.id}/$g'),
  ],
};

Map<String, dynamic> _groupToWire(ModifierGroup g, String usualId) => {
  if (g.id != usualId) 'i': g.id,
  'n': g.name,
  if (g.min != 0) 'lo': g.min,
  'hi': ?g.max,
  'o': [
    for (var o = 0; o < g.options.length; o++)
      _optionToWire(g.options[o], '${g.id}/$o'),
  ],
};

Map<String, dynamic> _optionToWire(ModifierOption o, String usualId) => {
  if (o.id != usualId) 'i': o.id,
  'n': o.name,
  if (o.surchargeCents != 0) 's': o.surchargeCents,
  if (o.isDefault) 'd': 1,
  't': ?o.taxRate?.percent,
  'p': ?o.depositCents,
};

/// Liest, was [catalogToWire] schreibt. Die Stellen sind die Reihenfolge
/// (0, 1, 2, …); jeder Artikel ist im Verkauf. Wirft [FormatException] bei
/// Unlesbarem.
Catalog catalogFromWire(Map<String, dynamic> json) {
  final categories = [
    for (final (n, raw) in _list(json, 'k').indexed)
      () {
        final pair = _asList(raw, 'Kategorie');
        if (pair.length != 2) throw const FormatException('Kategorie');
        return Category(
          id: _asString(pair[0], 'Kategorie'),
          name: _asString(pair[1], 'Kategorie'),
          position: n,
        );
      }(),
  ];
  final templates = [
    for (final raw in _list(json, 't')) _templateFromWire(_asMap(raw, 't')),
  ];
  String? category;
  final items = <Item>[];
  for (final (n, raw) in _list(json, 'i').indexed) {
    final m = _asMap(raw, 'Artikel');
    final k = m['k'];
    if (k is int) {
      if (k < 0 || k >= categories.length) {
        throw FormatException('Kategorie $k');
      }
      category = categories[k].id;
    } else if (k is String) {
      category = k;
    } else if (k != null || category == null) {
      throw const FormatException('Artikel ohne Kategorie');
    }
    final t = m['m'];
    final String? templateId;
    if (t is int) {
      if (t < 0 || t >= templates.length) throw FormatException('Vorlage $t');
      templateId = templates[t].id;
    } else {
      templateId = _optString(m, 'm');
    }
    final a = _optString(m, 'a');
    items.add(
      Item(
        id: _string(m, 'i'),
        name: _string(m, 'n'),
        priceCents: _int(m, 'p'),
        categoryId: category,
        taxRate: _rate(m['t'] ?? TaxRate.normal.percent),
        depositCents: _optInt(m, 'd') ?? 0,
        tags: {
          for (final g in _list(m, 'g'))
            ?ItemTag.values.where((t) => t.name == g).firstOrNull,
        },
        info: _optString(m, 'f'),
        templateId: templateId,
        favorite: m['v'] == 1,
        position: n,
        allergens: a == null
            ? null
            : {
                for (final l in a.split(''))
                  if (allergenLetters.contains(l)) l,
              },
      ),
    );
  }
  return Catalog(
    business: BusinessInfo(name: _string(json, 'n')),
    categories: List.unmodifiable(categories),
    items: List.unmodifiable(items),
    templates: List.unmodifiable(templates),
  );
}

ModifierTemplate _templateFromWire(Map<String, dynamic> m) {
  final id = _string(m, 'i');
  return ModifierTemplate(
    id: id,
    name: _optString(m, 'n') ?? id,
    groups: [
      for (final (g, raw) in _list(m, 'g').indexed)
        () {
          final gm = _asMap(raw, 'Gruppe');
          final gid = _optString(gm, 'i') ?? '$id/$g';
          return ModifierGroup(
            id: gid,
            name: _string(gm, 'n'),
            min: _optInt(gm, 'lo') ?? 0,
            max: _optInt(gm, 'hi'),
            options: [
              for (final (o, rawOption) in _list(gm, 'o').indexed)
                () {
                  final om = _asMap(rawOption, 'Option');
                  final t = om['t'];
                  return ModifierOption(
                    id: _optString(om, 'i') ?? '$gid/$o',
                    name: _string(om, 'n'),
                    surchargeCents: _optInt(om, 's') ?? 0,
                    isDefault: om['d'] == 1,
                    taxRate: t == null ? null : _rate(t),
                    depositCents: _optInt(om, 'p'),
                  );
                }(),
            ],
          );
        }(),
    ],
  );
}

/// 16 Hex-Zeichen: der Anfang von SHA-256 über das JSON von [catalogToWire].
String menuStampOf(Catalog c) => menuStampOfWire(catalogToWire(c));

/// Wie [menuStampOf], für eine Speisekarte, die schon in der Form von
/// [catalogToWire] vorliegt (auch so, wie `jsonDecode` sie liefert: die
/// Reihenfolge der Schlüssel bleibt, also auch das JSON).
String menuStampOfWire(Map<String, dynamic> wire) =>
    sha256.convert(utf8.encode(jsonEncode(wire))).toString().substring(0, 16);

/// Bestellung ohne den Entwurf der Kassa und ohne die Kennung der Zahlung:
/// `locked` ist nur ja oder nein.
///
/// Form: `i` Kennung, `k` nur an der Theke, `n` Nummer, `a` geöffnet (ms
/// seit 1970), `w` zuständig `[id, name]`, `b` geöffnet von, nur wenn es
/// jemand anderer ist, `x` gesperrt, `ic` Zwischenrechnung passt, `cc`
/// abgerufener Gang, wenn nicht 1, `l` die Zeilen. Eine Zeile nennt Runde,
/// Kennung der Runde, Zeit und Person nur, wenn sie sich gegenüber der Zeile
/// davor ändern, die Stelle nur, wenn sie nicht die nächste ist, Preise je
/// Stück nur, wenn sie nicht aus dem Schnappschuss folgen, und ihre Gründe
/// für Storno selbst (`cr`). Die Kategorie der Zeile geht nicht mit: das
/// Handgerät braucht sie nicht, beim Lesen ist sie leer.
Map<String, dynamic> orderToWire(Order o) {
  final openedMs = o.openedAt.millisecondsSinceEpoch;
  final lines = <Map<String, dynamic>>[];
  OrderLine? prev;
  for (final l in o.lines) {
    final sameRound = prev != null && prev.round == l.round;
    final s = l.snapshot;
    final at = l.createdAt.millisecondsSinceEpoch - openedMs;
    final reasons = o.cancelReasons[l.id];
    lines.add({
      'i': l.id,
      if (prev == null || prev.round != l.round) 'r': l.round,
      if (prev == null || prev.roundId != l.roundId) 'ri': l.roundId,
      if (l.position != (sameRound ? prev.position + 1 : 0)) 'p': l.position,
      if (prev == null ||
          prev.createdAt.millisecondsSinceEpoch - openedMs != at)
        'at': at,
      if (prev == null ||
          prev.staffId != l.staffId ||
          prev.staffName != l.staffName)
        'w': [l.staffId, l.staffName],
      'it': s.itemId,
      'n': s.name,
      'f': ?s.info,
      'pr': s.priceCents,
      if (s.taxRate != TaxRate.normal) 't': s.taxRate.percent,
      if (s.depositCents != 0) 'd': s.depositCents,
      if (s.options.isNotEmpty)
        'o': [for (final x in s.options) _optionSnapshotToWire(x)],
      if (l.unitPriceCents != _derivedPrice(s)) 'up': l.unitPriceCents,
      if (l.unitDepositCents != _derivedDeposit(s)) 'ud': l.unitDepositCents,
      if (!l.forKitchen) 'fk': 0,
      if (l.station != (l.forKitchen ? kitchenStation : '')) 'st': l.station,
      if (l.course != 1) 'c': l.course,
      'q': l.orderedQuantity,
      if (l.cancelledQuantity != 0) 'x': l.cancelledQuantity,
      if (l.paidQuantity != 0) 'pd': l.paidQuantity,
      if (reasons != null && reasons.isNotEmpty)
        'cr': [for (final r in reasons) r.wire],
    });
    prev = l;
  }
  return {
    'i': o.id,
    if (o.kind != OrderKind.table) 'k': o.kind.wire,
    'n': o.number,
    if (o.state != OrderState.open) 's': o.state.wire,
    'a': openedMs,
    'z': ?o.closedAt?.millisecondsSinceEpoch,
    'w': [o.ownerId, o.ownerName],
    if (o.openedById != o.ownerId || o.openedByName != o.ownerName)
      'b': [o.openedById, o.openedByName],
    if (o.isLocked) 'x': 1,
    if (o.interimCurrent) 'ic': 1,
    if (o.courseCalled != 1) 'cc': o.courseCalled,
    if (lines.isNotEmpty) 'l': lines,
  };
}

int _derivedPrice(OrderLineSnapshot s) =>
    s.priceCents + s.options.fold(0, (sum, o) => sum + o.surchargeCents);

int _derivedDeposit(OrderLineSnapshot s) =>
    s.depositCents + s.options.fold(0, (sum, o) => sum + (o.depositCents ?? 0));

Map<String, dynamic> _optionSnapshotToWire(OrderOptionSnapshot o) => {
  'i': o.id,
  'g': o.groupName,
  'n': o.name,
  if (o.surchargeCents != 0) 's': o.surchargeCents,
  't': ?o.taxRate?.percent,
  'p': ?o.depositCents,
};

/// Liest, was [orderToWire] schreibt: leerer Entwurf, gesperrt heißt
/// `lockedByPaymentId: 'locked'`. Wirft [FormatException] bei Unlesbarem.
Order orderFromWire(Map<String, dynamic> json) {
  final id = _string(json, 'i');
  final openedAt = _time(_int(json, 'a'));
  final owner = _pair(json['w'], 'w');
  final opener = json['b'] == null ? owner : _pair(json['b'], 'b');
  final lines = <OrderLine>[];
  final reasons = <String, List<CancelReason>>{};
  OrderLine? prev;
  for (final raw in _list(json, 'l')) {
    final m = _asMap(raw, 'Zeile');
    final lineId = _string(m, 'i');
    final round = _optInt(m, 'r') ?? prev?.round;
    final roundId = _optString(m, 'ri') ?? prev?.roundId;
    final atMs = _optInt(m, 'at');
    final createdAt = atMs == null
        ? prev?.createdAt
        : _time(openedAt.millisecondsSinceEpoch + atMs);
    final staff = m['w'] == null
        ? (prev == null ? null : (prev.staffId, prev.staffName))
        : _pair(m['w'], 'w');
    if (round == null ||
        roundId == null ||
        createdAt == null ||
        staff == null) {
      throw const FormatException('Erste Zeile ohne Runde, Zeit oder Person');
    }
    final position =
        _optInt(m, 'p') ??
        (prev != null && prev.round == round ? prev.position + 1 : 0);
    final t = m['t'];
    final snapshot = OrderLineSnapshot(
      itemId: _string(m, 'it'),
      name: _string(m, 'n'),
      info: _optString(m, 'f'),
      priceCents: _int(m, 'pr'),
      taxRate: t == null ? TaxRate.normal : _rate(t),
      depositCents: _optInt(m, 'd') ?? 0,
      categoryId: '',
      options: List.unmodifiable([
        for (final o in _list(m, 'o')) _optionSnapshotFromWire(_asMap(o, 'o')),
      ]),
    );
    final forKitchen = m['fk'] != 0;
    final line = OrderLine(
      id: lineId,
      orderId: id,
      roundId: roundId,
      round: round,
      position: position,
      snapshot: snapshot,
      unitPriceCents: _optInt(m, 'up'),
      unitDepositCents: _optInt(m, 'ud'),
      forKitchen: forKitchen,
      station: _optString(m, 'st'),
      course: _optInt(m, 'c') ?? 1,
      orderedQuantity: _int(m, 'q'),
      cancelledQuantity: _optInt(m, 'x') ?? 0,
      paidQuantity: _optInt(m, 'pd') ?? 0,
      createdAt: createdAt,
      staffId: staff.$1,
      staffName: staff.$2,
    );
    final cr = _list(m, 'cr');
    if (cr.isNotEmpty) {
      reasons[lineId] = List.unmodifiable([
        for (final r in cr) CancelReason.fromWire(_asString(r, 'cr')),
      ]);
    }
    lines.add(line);
    prev = line;
  }
  final closed = _optInt(json, 'z');
  final state = _optString(json, 's');
  final kind = _optString(json, 'k');
  return Order(
    id: id,
    kind: kind == null ? OrderKind.table : OrderKind.fromWire(kind),
    number: _int(json, 'n'),
    state: state == null ? OrderState.open : OrderState.fromWire(state),
    openedAt: openedAt,
    openedById: opener.$1,
    openedByName: opener.$2,
    ownerId: owner.$1,
    ownerName: owner.$2,
    closedAt: closed == null ? null : _time(closed),
    lines: List.unmodifiable(lines),
    lockedByPaymentId: json['x'] == 1 ? 'locked' : null,
    interimCurrent: json['ic'] == 1,
    cancelReasons: reasons,
    courseCalled: _optInt(json, 'cc') ?? 1,
  );
}

OrderOptionSnapshot _optionSnapshotFromWire(Map<String, dynamic> m) {
  final t = m['t'];
  return OrderOptionSnapshot(
    id: _string(m, 'i'),
    groupName: _string(m, 'g'),
    name: _string(m, 'n'),
    surchargeCents: _optInt(m, 's') ?? 0,
    taxRate: t == null ? null : _rate(t),
    depositCents: _optInt(m, 'p'),
  );
}

// Lesen mit FormatException statt TypeError. Auch für mirror.dart.

DateTime _time(int ms) => DateTime.fromMillisecondsSinceEpoch(ms);

TaxRate _rate(Object? percent) {
  if (percent is! int) throw FormatException('Steuersatz $percent');
  try {
    return TaxRate.fromPercent(percent);
  } on ArgumentError {
    throw FormatException('Steuersatz $percent');
  }
}

(String, String) _pair(Object? raw, String what) {
  final l = _asList(raw, what);
  if (l.length != 2) throw FormatException(what);
  return (_asString(l[0], what), _asString(l[1], what));
}

String _string(Map<String, dynamic> m, String key) => _asString(m[key], key);

String? _optString(Map<String, dynamic> m, String key) =>
    m[key] == null ? null : _asString(m[key], key);

int _int(Map<String, dynamic> m, String key) {
  final v = m[key];
  if (v is! int) throw FormatException('$key ist keine Zahl: $v');
  return v;
}

int? _optInt(Map<String, dynamic> m, String key) =>
    m[key] == null ? null : _int(m, key);

/// Eine fehlende Liste ist leer.
List<dynamic> _list(Map<String, dynamic> m, String key) =>
    m[key] == null ? const [] : _asList(m[key], key);

String _asString(Object? v, String what) {
  if (v is! String) throw FormatException('$what ist kein Text: $v');
  return v;
}

List<dynamic> _asList(Object? v, String what) {
  if (v is! List) throw FormatException('$what ist keine Liste');
  return v;
}

Map<String, dynamic> _asMap(Object? v, String what) {
  if (v is! Map<String, dynamic>) throw FormatException('$what ist kein Objekt');
  return v;
}
