// Aufbau des Küchenbons: aus einem gespeicherten Bon, dem Wörterbuch und der
// Küchensprache die Zeilen des Zettels. Reines Dart, ohne Flutter. Keine
// Preise, keine Summe. Gezeichnet und gedruckt wird er an anderer Stelle.

import '../core/app_language.dart';
import 'cart.dart' show isReservedItemId;
import 'catalog.dart';
import 'menu_dictionary.dart';
import 'order.dart';
import 'receipt.dart';
import 'station.dart';

/// Wofür der Zettel gedruckt wird.
enum KitchenTicketKind { order, voided, copy, sample, moved, call }

class KitchenLine {
  const KitchenLine({
    required this.quantity,
    required this.name,
    this.info,
    this.options = const [],
    this.heading,
  });

  /// Immer positiv, auch beim Storno-Bon.
  final int quantity;
  final String name;
  final String? info;
  final List<String> options;

  /// Eine dicke Überschrift über dieser Zeile ("2. GANG: WARTEN"), sonst
  /// `null`.
  final String? heading;
}

class KitchenTicket {
  const KitchenTicket({
    required this.language,
    required this.kind,
    required this.title,
    this.banner,
    this.number,
    required this.time,
    required this.staffName,
    required this.lines,
    this.orderName,
    this.note,
  });

  final AppLanguage language;
  final KitchenTicketKind kind;

  /// "KÜCHE" in der Küchensprache, bei einer weiteren Station ihr Name
  /// ("BAR") in der Sprache der Station.
  final String title;

  /// "STORNO", "KOPIE", "PROBE" oder "ABRUF" in der Küchensprache, sonst
  /// `null`.
  final String? banner;

  /// Die Bon-Nummer; `null` bei einem Zettel einer Bestellung (es gibt noch
  /// keinen Bon).
  final int? number;
  final DateTime time;
  final String staffName;
  final List<KitchenLine> lines;

  /// "Tisch 5" in der Küchensprache; steht groß oben statt der Bon-Nummer.
  final String? orderName;

  /// Bei einem Tischwechsel: "Tisch 5 ist jetzt Tisch 8" in der
  /// Küchensprache.
  final String? note;
}

/// Die festen Texte des Zettels in der Küchensprache.
class KitchenTexts {
  const KitchenTexts({
    required this.title,
    required this.voided,
    required this.copy,
    required this.sample,
    this.table = _tableDe,
    this.counter = _counterDe,
    this.movedTo = _movedToDe,
    String Function(String stationKey)? station,
    this.courseHold = _courseHoldDe,
    this.call = 'ABRUF',
    this.course = _courseDe,
    // Der Parameter heißt wie die Methode [station], das Feld nicht.
    // ignore: prefer_initializing_formals
  }) : _station = station;

  final String title;
  final String voided;
  final String copy;
  final String sample;

  /// "Tisch 5" in der Küchensprache.
  final String Function(int number) table;

  /// "Theke 3" in der Küchensprache.
  final String Function(int number) counter;

  /// "Tisch 5 ist jetzt Tisch 8" in der Küchensprache.
  final String Function(String from, String to) movedTo;

  final String Function(String stationKey)? _station;

  /// Der Name der Station ("KÜCHE", "BAR", "KALTE KÜCHE") in der Sprache des
  /// Zettels. Für die Küche immer [title].
  String station(String stationKey) => stationKey == kitchenStation
      ? title
      : (_station ?? _stationDe)(stationKey);

  /// "2. GANG: WARTEN" in der Küchensprache.
  final String Function(int course) courseHold;

  /// "ABRUF" in der Küchensprache.
  final String call;

  /// "2. Gang" in der Küchensprache.
  final String Function(int course) course;
}

String _stationDe(String key) => switch (key) {
  'bar' => 'BAR',
  'schank' => 'SCHANK',
  'grill' => 'GRILL',
  'pizza' => 'PIZZA',
  'sushi' => 'SUSHI',
  'cold' => 'KALTE KÜCHE',
  'dessert' => 'DESSERT',
  'kitchen2' => 'KÜCHE 2',
  _ => key.toUpperCase(),
};
String _courseHoldDe(int course) => '$course. GANG: WARTEN';
String _courseDe(int course) => '$course. Gang';

String _tableDe(int number) => 'Tisch $number';
String _counterDe(int number) => 'Theke $number';
String _movedToDe(String from, String to) => '$from ist jetzt $to';

/// `null`, wenn der Bon kein Verkauf oder Storno ist oder keine Zeile für die
/// Küche hat. Freie Beträge, "Pfand zurück" und Gutscheine kommen nie auf
/// den Zettel. Ein Artikel, den [categoryOfItem] nicht kennt (gelöscht),
/// zählt als Küche.
KitchenTicket? buildKitchenTicket(
  Receipt receipt, {
  required AppLanguage language,
  required KitchenTexts texts,
  required MenuDictionary dictionary,
  required Map<String, String> categoryOfItem,
  required Set<String> skipCategories,
  bool copy = false,
  int? voidedNumber,
  StationRouting? routing,
  String station = kitchenStation,
}) {
  final isVoid = receipt.kind == ReceiptKind.voided;
  if (receipt.kind != ReceiptKind.sale && !isVoid) return null;

  final lines = [
    for (final l in receipt.lines)
      if (!isReservedItemId(l.itemId) &&
          (routing == null
              ? station == kitchenStation &&
                    !skipCategories.contains(categoryOfItem[l.itemId])
              : routing.stationOf(categoryOfItem[l.itemId] ?? '') == station))
        KitchenLine(
          quantity: l.quantity.abs(),
          name: dictionary.text(l.name, language),
          info: dictionary.textOrNull(l.info, language),
          options: [
            for (final o in l.options) dictionary.text(o.optionName, language),
          ],
        ),
  ];
  if (lines.isEmpty) return null;

  final kind = isVoid
      ? KitchenTicketKind.voided
      : copy
      ? KitchenTicketKind.copy
      : KitchenTicketKind.order;
  return KitchenTicket(
    language: language,
    kind: kind,
    title: texts.station(station),
    banner: switch (kind) {
      KitchenTicketKind.voided => texts.voided,
      KitchenTicketKind.copy => texts.copy,
      _ => null,
    },
    number: isVoid ? (voidedNumber ?? receipt.number) : receipt.number,
    time: receipt.createdAt,
    staffName: receipt.staffName,
    lines: lines,
  );
}

/// Beispiel-Küchenbon für die Vorschau und die Probe: die ersten drei aktiven
/// Artikel aus Kategorien für die Küche mit Anzahl 2, 1, 1; beim ersten bis zu
/// zwei Optionen seiner Vorlage (je Gruppe die vorgewählte, sonst die erste).
/// Gibt es keinen solchen Artikel, steht eine Zeile mit dem Probe-Text da.
KitchenTicket sampleKitchenTicket(
  Catalog catalog, {
  required AppLanguage language,
  required KitchenTexts texts,
  required MenuDictionary dictionary,
  required Set<String> skipCategories,
  required DateTime now,
  StationRouting? routing,
  String station = kitchenStation,
}) {
  final items = [
    for (final i in catalog.items)
      if (i.inSale &&
          (routing == null
              ? station == kitchenStation &&
                    !skipCategories.contains(i.categoryId)
              : routing.stationOf(i.categoryId) == station))
        i,
  ].take(3).toList();

  const quantities = [2, 1, 1];
  final lines = <KitchenLine>[];
  for (var n = 0; n < items.length; n++) {
    final item = items[n];
    final options = <String>[];
    final template = n == 0 ? catalog.templateOf(item) : null;
    if (template != null) {
      for (final group in template.groups) {
        if (options.length == 2) break;
        if (group.options.isEmpty) continue;
        final option = group.options.firstWhere(
          (o) => o.isDefault,
          orElse: () => group.options.first,
        );
        options.add(dictionary.text(option.name, language));
      }
    }
    lines.add(
      KitchenLine(
        quantity: quantities[n],
        name: dictionary.text(item.name, language),
        info: dictionary.textOrNull(item.info, language),
        options: options,
      ),
    );
  }
  if (lines.isEmpty) {
    lines.add(KitchenLine(quantity: 1, name: texts.sample));
  }
  return KitchenTicket(
    language: language,
    kind: KitchenTicketKind.sample,
    title: texts.station(station),
    banner: texts.sample,
    number: 128,
    time: now,
    staffName: texts.sample,
    lines: lines,
  );
}

String _orderName(Order order, KitchenTexts texts) => switch (order.kind) {
  OrderKind.table => texts.table(order.number),
  OrderKind.counter => texts.counter(order.number),
};

KitchenLine _lineOf(
  OrderLine line,
  int quantity,
  AppLanguage language,
  MenuDictionary dictionary, {
  String? heading,
}) => KitchenLine(
  heading: heading,
  quantity: quantity,
  name: dictionary.text(line.snapshot.name, language),
  info: dictionary.textOrNull(line.snapshot.info, language),
  options: [
    for (final o in line.snapshot.options) dictionary.text(o.name, language),
  ],
);

/// Der Zettel für die Runde [round] von [order]: nur Zeilen mit `forKitchen`,
/// mit der bestellten Menge. `null`, wenn die Runde keine solche Zeile hat.
/// Mit [copy] trägt er "KOPIE". [time] und [staffName] stehen unter dem Namen
/// der Bestellung (bei der ersten Ausgabe: Zeit und Person der Runde).
KitchenTicket? buildRoundTicket(
  Order order,
  int round, {
  required AppLanguage language,
  required KitchenTexts texts,
  required MenuDictionary dictionary,
  required DateTime time,
  required String staffName,
  bool copy = false,
  String station = kitchenStation,
  int courseCalledThen = 1,
}) {
  final mine = [
    for (final l in order.lines)
      if (l.round == round && l.station == station) l,
  ];
  final lines = <KitchenLine>[];
  for (final l in mine) {
    if (l.course <= courseCalledThen) {
      lines.add(_lineOf(l, l.orderedQuantity, language, dictionary));
    }
  }
  final waiting = {
    for (final l in mine)
      if (l.course > courseCalledThen) l.course,
  }.toList()..sort();
  for (final course in waiting) {
    var first = true;
    for (final l in mine) {
      if (l.course != course) continue;
      lines.add(
        _lineOf(
          l,
          l.orderedQuantity,
          language,
          dictionary,
          heading: first ? texts.courseHold(course) : null,
        ),
      );
      first = false;
    }
  }
  if (lines.isEmpty) return null;
  return KitchenTicket(
    language: language,
    kind: copy ? KitchenTicketKind.copy : KitchenTicketKind.order,
    title: texts.station(station),
    banner: copy ? texts.copy : null,
    time: time,
    staffName: staffName,
    lines: lines,
    orderName: _orderName(order, texts),
  );
}

/// Der Storno-Zettel für [cancelled]: nur Zeilen, die beim Bestellen für die
/// Küche waren (`forKitchen` der Zeile, nicht die Speisekarte von heute).
/// `null`, wenn keine übrig bleibt.
KitchenTicket? buildCancelTicket(
  Order order,
  List<({OrderLine line, int quantity})> cancelled, {
  required AppLanguage language,
  required KitchenTexts texts,
  required MenuDictionary dictionary,
  required DateTime time,
  required String staffName,
  String station = kitchenStation,
}) {
  final lines = [
    for (final c in cancelled)
      if (c.line.station == station && c.quantity > 0)
        _lineOf(c.line, c.quantity, language, dictionary),
  ];
  if (lines.isEmpty) return null;
  return KitchenTicket(
    language: language,
    kind: KitchenTicketKind.voided,
    title: texts.station(station),
    banner: texts.voided,
    time: time,
    staffName: staffName,
    lines: lines,
    orderName: _orderName(order, texts),
  );
}

/// Der kleine Zettel beim Tischwechsel: [fromName] und [toName] schon in der
/// Küchensprache ("Tisch 5", "Tisch 8").
KitchenTicket buildMoveTicket({
  required String fromName,
  required String toName,
  required AppLanguage language,
  required KitchenTexts texts,
  required DateTime time,
  required String staffName,
  String station = kitchenStation,
}) => KitchenTicket(
  language: language,
  kind: KitchenTicketKind.moved,
  title: texts.station(station),
  time: time,
  staffName: staffName,
  lines: const [],
  orderName: toName,
  note: texts.movedTo(fromName, toName),
);

/// Der Zettel "ABRUF" für [course] an [station]: die Zeilen dieser Station mit
/// der Menge aus dem Eintrag im Protokoll (bestellt minus storniert in diesem
/// Moment). Zeilen mit Menge 0 stehen nicht darauf. `null`, wenn keine übrig
/// bleibt.
KitchenTicket? buildCallTicket(
  Order order, {
  required int course,
  required List<({OrderLine line, int quantity})> lines,
  required String station,
  required AppLanguage language,
  required KitchenTexts texts,
  required MenuDictionary dictionary,
  required DateTime time,
  required String staffName,
}) {
  final mine = [
    for (final c in lines)
      if (c.line.station == station && c.quantity > 0)
        _lineOf(c.line, c.quantity, language, dictionary),
  ];
  if (mine.isEmpty) return null;
  return KitchenTicket(
    language: language,
    kind: KitchenTicketKind.call,
    title: texts.station(station),
    banner: texts.call,
    time: time,
    staffName: staffName,
    lines: mine,
    orderName: _orderName(order, texts),
    note: texts.course(course),
  );
}
